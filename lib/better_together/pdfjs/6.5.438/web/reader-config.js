// Added by bin/vendor_pdfjs.
(function () {
  function configure() {
    var options = window.PDFViewerApplicationOptions;
    options.set('disableAutoFetch', true);
    options.set('disableStream', true);
    options.set('enableScripting', false);
    options.set('annotationEditorMode', -1); // no highlight, draw or text tools: this is for reading
    options.set('disablePageLabels', true); // plain page numbers, not labels such as "TitlePg1"
    options.set('defaultUrl', '');
  }
  document.addEventListener('webviewerloaded', configure);
  // In a frame the viewer announces itself on the surrounding page's document instead.
  try { if (window.parent !== window) window.parent.document.addEventListener('webviewerloaded', configure, { once: true }); } catch (e) {}
})();
