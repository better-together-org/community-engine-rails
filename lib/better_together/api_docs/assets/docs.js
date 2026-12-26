// Starts Swagger UI for the API reference page. External file so the page needs no inline script.
(function () {
  const mount = document.getElementById('swagger-ui')
  const url = mount.dataset.documentUrl
  const showError = () => { document.getElementById('api-docs-load-error').hidden = false }

  // Swagger UI leaves some of its selects unnamed for screen readers; name each one after its column or label.
  const nameSelects = () => mount.querySelectorAll('select:not([aria-label])').forEach((select) => {
    const label = select.closest('label')
    const text = (label && label.textContent) || select.getAttribute('aria-controls') || select.className
    const option = select.options[0]
    select.setAttribute('aria-label', label && label.htmlFor === 'servers' ? mount.dataset.serversLabel : (text || option.text).trim())
  })
  // Deep linking puts a link inside each operation's button. The button already sets the address when pressed,
  // so the inner link is made inert rather than leaving one control nested in another.
  const unnestLinks = () => mount.querySelectorAll('.opblock-summary-control a[href]').forEach((link) => link.removeAttribute('href'))
  // Long examples scroll, so the keyboard must be able to reach them.
  const focusExamples = () => mount.querySelectorAll('pre.microlight:not([tabindex])').forEach((pre) => pre.setAttribute('tabindex', '0'))
  new MutationObserver(() => { nameSelects(); unnestLinks(); focusExamples() }).observe(mount, { childList: true, subtree: true })

  fetch(url, { credentials: 'same-origin' })
    .then((response) => {
      if (!response.ok) return showError()

      const ui = window.SwaggerUIBundle({
        url: url,
        domNode: mount,
        deepLinking: true,
        validatorUrl: null,
        oauth2RedirectUrl: new URL(mount.dataset.oauthRedirect, window.location.origin).href
      })
      // CE requires PKCE on the authorization code flow.
      ui.initOAuth({ usePkceWithAuthorizationCodeGrant: true })
    })
    .catch(showError)
})()
