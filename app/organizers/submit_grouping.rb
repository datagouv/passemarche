# frozen_string_literal: true

class SubmitGrouping < ApplicationOrganizer
  organize MarkGroupingAsSubmitted,
    PurgeRemovedTypologyAnswers,
    QueueGroupingSubmissionWebhook,
    NotifyCoTraitantsOfGroupingSubmission
end
