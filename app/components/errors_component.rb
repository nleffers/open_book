# The reasons a form was refused. The action is what it was for, such as "this account from being created". autofocus puts the keyboard
# here, so a screen reader reads it out.
class ErrorsComponent < ApplicationComponent
  def initialize(record:, action:)
    @record = record
    @action = action
  end

  private
    attr_reader :record, :action

    def errors
      record.errors
    end
end
