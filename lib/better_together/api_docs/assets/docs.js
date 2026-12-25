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
  new MutationObserver(nameSelects).observe(mount, { childList: true, subtree: true })

  fetch(url, { credentials: 'same-origin' })
    .then((response) => {
      if (!response.ok) return showError()

      window.SwaggerUIBundle({ url: url, domNode: mount, deepLinking: false, validatorUrl: null })
    })
    .catch(showError)
})()
