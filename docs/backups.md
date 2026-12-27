# Backups

Every day at 08:00 UTC, staging and production each copy their database, encrypt it and upload it to Cloudflare R2, where it's kept for
30 days. [Decision record 0024](decisions/0024-backups.md) has the reasons.

## What's in one

Everything in the app's main database: accounts, projects, chapters, comments and the rest. These aren't in it:

- **Uploaded files.** They're never in the database, and the storage folder isn't backed up.
- **The cache, queue, cable and errors databases.** The app creates them again, empty.
- **The keys.** `docs/secrets.md` covers backing those up.

Reading a backup takes two keys, and neither is stored with it:

| Key | What it opens | Where it is |
|---|---|---|
| The backup key, made with `age-keygen` | The file | Only outside the repo and the servers. The servers have its public half, which can only encrypt. |
| `config/credentials/<environment>.key` | The chapters' titles and text, which are also encrypted inside the database | `docs/secrets.md` |

## Setting it up

Done once for each environment, except the key, which both share.

1. **In Cloudflare, make a private R2 bucket.** In its settings:
   - **Bucket lock rules:** keep every object for 29 days. Nothing can delete or replace a backup until then, including the server.
   - **Object lifecycle rules:** delete every object 30 days after it's uploaded.
2. **Make an R2 API token** with **Object Read & Write**, for that bucket only. Cloudflare shows its access key once.
3. **Make the backup key:**

   ```
   age-keygen -pq=false -o ~/open-book-backups.key
   ```

   It prints the public half. `-pq=false` makes the kind of key that the servers' version of `age` can use. Keep the file with the
   backups of the other keys.
4. **Add this to the environment's credentials** (`docs/secrets.md` has the command), then commit and deploy:

   ```yaml
   backups:
     endpoint: https://<account ID>.r2.cloudflarestorage.com
     bucket: <the bucket's name>
     access_key_id: <from step 2>
     secret_access_key: <from step 2>
     public_key: <from step 3, starting with age1>
   ```

## Making one now

```
bin/kamal app exec --reuse -d staging "bin/rails runner DatabaseBackup.create"
```

## Checking that one can be restored

This is safe at any time. It restores into a temporary database on your Mac, reads every chapter, prints what it found and deletes the
database again.

1. In Cloudflare, open the bucket and download a backup. They're named after when they were made, in UTC.
2. From the repo:

   ```
   script/restore-backup.sh staging ~/Downloads/2027-01-05T080000Z.dump.age ~/open-book-backups.key
   ```

`age` warns that a future quantum computer could decrypt the file. That's about the kind of key, and doesn't mean anything is wrong.

## Restoring onto a server

**This replaces the server's whole database.** Everything since the backup is lost, and anything deleted since then comes back,
including accounts.

If the server is new, follow `docs/servers.md` first, up to and including the deploy. The steps are for staging. For production, use
`-d production` and `open-book.nleffers.dev`.

1. **Check the backup** as above, so you know it can be read before anything is replaced.
2. **Make a backup of how things are now,** if the database still works.
3. **Note which version is running, then stop the app.** Postgres keeps running, and won't replace a database that's in use.

   ```
   bin/kamal app version -d staging
   bin/kamal app stop -d staging
   ```

4. **Restore it.** It's decrypted on your Mac, so the backup key never goes to the server.

   ```
   age --decrypt --identity ~/open-book-backups.key ~/Downloads/2027-01-05T080000Z.dump.age |
     ssh -i ~/.ssh/openbook_deploy deploy@staging-open-book.nleffers.dev \
     docker exec -i open_book-db pg_restore --username open_book --dbname postgres --clean --if-exists --create --exit-on-error
   ```

   No output from `pg_restore` means it worked. If it stops partway, run it again before starting the app.
5. **Start the app,** with the version from step 3. Without it, Kamal looks for the commit that's checked out on your Mac. The app runs any
   migrations that are newer than the backup.

   ```
   bin/kamal app start -d staging --version <version>
   ```

6. **Check it:** sign in and open a chapter.

These steps were tried on staging on 2026-12-26. It was down for about 45 seconds.

## If a backup fails

The error is on that environment's `/solid_errors` page, and is emailed like any other. Nothing tells you if the job never starts, so
look in the bucket now and then.
