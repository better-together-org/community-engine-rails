import { Controller } from "@hotwired/stimulus"

// Scrolls newly-broadcast comments into view as they're appended by the
// turbo_stream_from(commentable) subscription, and keeps the reply counts of each thread current.
export default class extends Controller {
  connect() {
    this.registerAppendOnce();
    this.observeComments();
  }

  // Appends a new thread unless it is already on the page, where replacing it would drop its answers.
  registerAppendOnce() {
    if (!window.Turbo) return;

    window.Turbo.StreamActions.append_once ||= function () {
      this.targetElements.forEach((target) => {
        const content = this.templateContent;
        const id = content.firstElementChild?.id;
        if (!(id && document.getElementById(id))) target.append(content);
      });
    };
  }

  observeComments() {
    const callback = (mutations) => {
      const added = mutations.flatMap(mutation => Array.from(mutation.addedNodes))
        .filter(node => node.classList?.contains("comment-thread"));
      if (added.length === 0) return;

      this.recount();
      added[added.length - 1].scrollIntoView({ behavior: "smooth", block: "nearest" });
    };

    this.observer = new MutationObserver(callback);
    this.observer.observe(this.element, { childList: true, subtree: true });
  }

  recount() {
    this.element.querySelectorAll(".comment-replies").forEach((replies) => {
      const count = replies.querySelector("[data-reply-count]");
      const total = String(replies.querySelectorAll(".comment-thread").length);
      if (count.textContent !== total) count.textContent = total;
    });
  }

  disconnect() {
    if (this.observer) {
      this.observer.disconnect();
    }
  }
}
