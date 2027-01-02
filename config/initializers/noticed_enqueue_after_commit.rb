# frozen_string_literal: true

# Noticed queues its delivery job as soon as its own save returns, which inside a caller's transaction is
# before the commit. A worker that gets there first finds no record and discards the job, losing the message.
Rails.application.config.to_prepare do
  Noticed::EventJob.enqueue_after_transaction_commit = true
end
