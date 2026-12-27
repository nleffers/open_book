# Open Book

## Controllers

1. A controller only has the seven standard actions: `index`, `show`, `new`, `create`, `edit`, `update`, `destroy`.
2. Editing a record's own fields goes through that record's `update`, however many forms there are. Don't add a
   controller for one form or one field. For example, a draft's notes are saved by `DraftsController#update`.
3. Anything else done to a record gets its own sub-resource controller. The signs are an action that needs its own name,
   such as `close`, or an `update` that has to check which form was sent. For example, closing a ticket is
   `Support::ClosuresController#create`, and choosing which chapters readers can see is
   `ViewableChaptersController#update`.
4. A different kind of access gets its own controller: support pages, or links that work without signing in. For example,
   `UnsubscribesController`.

## Views

1. Pages don't query the database (`where`, `count`, `exists?` and so on). The controller does, and the page shows what it's
   given. The header and support's banner are the exceptions, because they're on every page.
2. Anything a page has to work out goes in a helper, or in the model if it's a fact about the record. For example, where a
   comment's buttons go is in `CommentsHelper`, and whether an invite has expired is `Invitation#expired?`.
3. A partial only uses what it's passed, and its first line says what that is: `<%# locals: (comment:, posting: nil) -%>`. Rails
   then raises an error if something is missing or misspelled. Kaminari's partials are the gem's own, so they don't have one.
4. Markup used more than once becomes a partial. Something that's styled the same way three or more times, such as a button or a
   list, gets a class in `application.css`.

## Where code goes

- `app/models` is only for models. Other classes and modules go in `lib`, which is autoloaded, and their specs in
  `spec/lib`. The one exception is `Current`, because Rails' authentication generator puts it in `app/models`.
