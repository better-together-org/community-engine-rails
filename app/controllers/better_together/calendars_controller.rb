# frozen_string_literal: true

module BetterTogether
  # CRUD for calendars
  class CalendarsController < FriendlyResourceController
    # GET /better_together/calendars
    def show
      @calendar = set_resource_instance
      authorize @calendar
      # next_occurrence_at (not starts_at): override- and recurrence-aware —
      # see Event#refresh_next_occurrence_at! — so a recurring event whose
      # original starts_at is long past still sorts correctly as upcoming.
      events = visible_calendar_events
      @upcoming_events = events.upcoming.order(:next_occurrence_at)
      @past_events = events.past.order(next_occurrence_at: :desc)
      # Grid views (month/week/day) need every occurrence in range, not just
      # upcoming, since navigating to a past month/week/day must still show
      # its events — expanded via CalendarOccurrenceExpander so a recurring
      # event renders on every occurrence date, not only its original
      # starts_at. Windowed (not a raw relation) to keep the expansion
      # bounded regardless of how far into the past/future the grid is
      # navigated.
      @calendar_events = BetterTogether::CalendarOccurrenceExpander.call(
        events: events.includes(:recurrence, cover_image_attachment: :blob),
        window_start: calendar_window_start,
        window_end: calendar_window_end
      )
    end

    # GET /better_together/calendars/:id/feed.ics
    # Returns ICS feed for calendar subscription
    # Supports token-based authentication for external calendar apps
    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def feed
      @calendar = set_resource_instance

      # Token-based authentication takes precedence over user authentication
      if params[:token].present?
        # Skip Pundit authorization for token-based access
        skip_authorization

        # Return 404 for invalid tokens to avoid leaking resource existence
        unless valid_subscription_token?
          head :not_found
          return
        end
      else
        # For calendars without token, require authentication and authorization
        unless user_signed_in?
          skip_authorization # Skip authorization before returning unauthorized
          head :unauthorized
          return
        end
        authorize @calendar
      end

      # A feed is read by calendar applications, so nothing held goes into it.
      events = BetterTogether::Event.without_held(feed_events).includes(:creator, :recurrence).order(:starts_at)

      # HTTP caching for improved performance
      # Calendar apps typically poll feeds every 15-60 minutes
      expires_in 1.hour, public: false # Private caching only (token-based auth)

      # Set ETag and Last-Modified headers for conditional GET support
      # Include locale and format in ETag to prevent serving wrong language/format
      last_modified_time = [@calendar.updated_at, events.maximum(:updated_at)].compact.max
      response.last_modified = last_modified_time if last_modified_time

      # Use SHA-256 for ETag generation (security best practice)
      # Include calendar ID, last modified time, locale, and format to ensure cache correctness
      cache_key = "#{@calendar.id}-#{last_modified_time}-#{I18n.locale}-#{request.format.symbol}-#{helpers.current_person&.id}"
      response.etag = Digest::SHA256.hexdigest(cache_key)

      # Return 304 Not Modified if content hasn't changed
      if request.fresh?(response)
        head :not_modified
        return
      end

      respond_to do |format|
        format.ics do
          ics_content = BetterTogether::Ics::Generator.new(events).generate
          send_data ics_content,
                    type: 'text/calendar; charset=utf-8',
                    disposition: "inline; filename=\"#{@calendar.slug}.ics\""
        end

        format.json do
          json_content = BetterTogether::CalendarExport::GoogleCalendarJson.new(events, viewer: helpers.current_person).generate
          send_data json_content,
                    type: 'application/json; charset=utf-8',
                    disposition: "inline; filename=\"#{@calendar.slug}.json\""
        end
      end
    end

    # GET /better_together/calendars/new
    def new
      @calendar = resource_instance
    end

    # GET /better_together/calendars/1/edit
    def edit; end

    # POST /better_together/calendars
    # def create
    #   @calendar = BetterTogether::Calendar.new(better_together_calendar_params)

    #   if @calendar.save
    #     redirect_to @calendar, notice: "Calendar was successfully created."
    #   else
    #     render :new, status: :unprocessable_content
    #   end
    # end

    # PATCH/PUT /better_together/calendars/1
    # def update
    #   if @calendar.update(better_together_calendar_params)
    #     redirect_to @calendar, notice: "Calendar was successfully updated.", status: :see_other
    #   else
    #     render :edit, status: :unprocessable_content
    #   end
    # end

    # DELETE /better_together/calendars/1
    def destroy
      @calendar.destroy!
      redirect_to better_together_calendars_url,
                  notice: t('flash.generic.destroyed', resource: t('resources.calendar')),
                  status: :see_other
    end

    private

    # A subscription token carries no viewer, so its feed lists the whole calendar.
    def feed_events
      params[:token].present? ? @calendar.events : visible_calendar_events
    end

    # Being able to open a calendar does not open its draft or private events, nor others' held ones.
    def visible_calendar_events
      visible = policy_scope(BetterTogether::Event).except(:includes, :preload, :eager_load, :order)
                                                   .reselect(BetterTogether::Event.arel_table[:id])
      BetterTogether::Event.without_held(@calendar.events.where(id: visible), except_author: helpers.current_person)
    end

    # simple_calendar's month/week/day grids all read the same params[:start_date]
    # on this one page — a ±6 week window around it safely covers a full month
    # grid (which can show up to 6 weeks of days) regardless of which tab is
    # active, without expanding occurrences across the entire event lifetime.
    def calendar_window_anchor
      Date.iso8601(params[:start_date])
    rescue ArgumentError, TypeError
      Date.current
    end

    def calendar_window_start
      calendar_window_anchor.beginning_of_day - 6.weeks
    end

    def calendar_window_end
      calendar_window_anchor.end_of_day + 6.weeks
    end

    def valid_subscription_token?
      return false unless @calendar&.subscription_token.present?

      ActiveSupport::SecurityUtils.secure_compare(
        @calendar.subscription_token,
        params[:token].to_s
      )
    end

    def permitted_attributes
      resource_class.extra_permitted_attributes + %i[community_id]
    end

    def resource_class
      BetterTogether::Calendar
    end
  end
end
