'use strict';

// Theme switcher: System (default), Light and Dark (Gruvbox), see style.css.
// "System" is the absence of the data-theme attribute: the stylesheet then
// follows prefers-color-scheme, live. The saved choice is also applied by a tiny
// inline script in <head> (before first paint), this file only wires the buttons.
(function () {
  var KEY = 'theme';
  var root = document.documentElement;
  var buttons = Array.prototype.slice.call(document.querySelectorAll('[data-theme-choice]'));

  function current() {
    var theme = root.getAttribute('data-theme');
    return theme === 'light' || theme === 'dark' ? theme : 'system';
  }

  function apply(choice) {
    if (choice === 'system') {
      root.removeAttribute('data-theme');
    } else {
      root.setAttribute('data-theme', choice);
    }
    buttons.forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.dataset.themeChoice === choice));
    });
  }

  function save(choice) {
    try {
      if (choice === 'system') {
        localStorage.removeItem(KEY);
      } else {
        localStorage.setItem(KEY, choice);
      }
    } catch (e) {
      // Storage can be blocked: the choice then only lasts for this page.
    }
  }

  buttons.forEach(function (button) {
    button.addEventListener('click', function () {
      var choice = button.dataset.themeChoice;
      apply(choice);
      save(choice);
    });
  });

  apply(current());
})();
