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

## Where code goes

- `app/models` is only for models. Other classes and modules go in `lib`, which is autoloaded, and their specs in
  `spec/lib`. The one exception is `Current`, because Rails' authentication generator puts it in `app/models`.
