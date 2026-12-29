/* Specimen wiring only (not part of the foundation): open/close the dialog. */
(function () {
  'use strict';
  var dialog = document.getElementById('specimen-dialog');
  var openButton = document.getElementById('open-dialog');
  if (!dialog || !openButton || typeof dialog.showModal !== 'function') return;
  openButton.addEventListener('click', function () { dialog.showModal(); });
  var closeButton = dialog.querySelector('[data-close-dialog]');
  if (closeButton) {
    closeButton.addEventListener('click', function () { dialog.close(); });
  }
})();
