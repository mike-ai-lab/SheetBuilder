/* MSHK STD SHEET — Panel JS */
'use strict';

// ------------------------------------------------------------------ tab router
function showTab(id) {
  document.querySelectorAll('.tab').forEach(t => t.classList.toggle('active', t.dataset.tab === id));
  document.querySelectorAll('.panel').forEach(p => p.classList.toggle('active', p.id === 'panel-' + id));
}

// ------------------------------------------------------------------ Ruby bridge
function rb(action, params) {
  if (typeof sketchup !== 'undefined') {
    sketchup.call(action, params || {});
  } else {
    console.log('[rb]', action, params);
  }
}

// ------------------------------------------------------------------ receive from Ruby
window.mshkReceive = function(msg) {
  if (msg.action === 'error') {
    status(msg.message, true);
  } else if (msg.action === 'status') {
    status(msg.message);
  }
};

// ------------------------------------------------------------------ status bar
function status(msg, isErr) {
  const bar = document.getElementById('statusbar');
  bar.textContent = msg;
  bar.classList.toggle('err', !!isErr);
}

// ------------------------------------------------------------------ helpers
function fieldVal(id) {
  const el = document.getElementById(id);
  return el ? el.value : '';
}
function collectFields(prefix) {
  const result = {};
  document.querySelectorAll(`[data-field^="${prefix}"]`).forEach(el => {
    result[el.dataset.field.replace(prefix + '_', '')] = el.value;
  });
  return result;
}

// ------------------------------------------------------------------ Sheet Builder
function sheetBuild() {
  rb('sheet_open', {});
  status('Opening Sheet Builder form…');
}
function sheetReset() {
  rb('sheet_reset', {});
  status('Sheet Builder fields reset to defaults.');
}

// ------------------------------------------------------------------ Section Marker
function sectionPlace() {
  rb('section_marker_place', collectFields('sm'));
  status('Click in the viewport to place — Esc to finish');
}

// ------------------------------------------------------------------ Detail Callout
function calloutPlace() {
  rb('detail_callout_place', collectFields('dc'));
  status('Click in the viewport to place — Esc to finish');
}

// ------------------------------------------------------------------ Material Tag
function tagPlace() {
  rb('material_tag_place', collectFields('mt'));
  status('Click in the viewport to place — Esc to finish');
}

// ------------------------------------------------------------------ Level Marker
function levelPlace() {
  rb('level_marker_place', collectFields('lm'));
  status('Click in the viewport to place — Esc to finish');
}

// ------------------------------------------------------------------ Break Line
function breakPlace() {
  rb('line_break_place', collectFields('lb'));
  status('Click in the viewport to place — Esc to finish');
}

// ------------------------------------------------------------------ ISO View
function isoRun() {
  rb('iso_view_run', collectFields('iso'));
  status('ISO applied to selection.');
}

// ------------------------------------------------------------------ init
document.addEventListener('DOMContentLoaded', () => {
  // wire tabs
  document.querySelectorAll('.tab').forEach(t => {
    t.addEventListener('click', () => showTab(t.dataset.tab));
  });
  showTab('sheet');
});
