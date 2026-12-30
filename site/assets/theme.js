/* SPDX-License-Identifier: GPL-3.0-or-later */
/* OpenMZD Docs Theme Toggle: Dark Obsidian (default) and Light Paper */
(function () {
  var STORAGE_KEY = "openmzd-theme";
  var root = document.documentElement;
  var btn = document.getElementById("theme-toggle");

  function currentTheme() {
    return root.getAttribute("data-theme") === "light" ? "light" : "dark";
  }

  function renderButton(theme) {
    if (!btn) return;
    var isLight = theme === "light";
    var label = btn.querySelector(".theme-label");
    var sun = btn.querySelector(".icon-sun");
    var moon = btn.querySelector(".icon-moon");
    btn.setAttribute("aria-pressed", isLight ? "true" : "false");
    btn.setAttribute("aria-label", isLight ? "Switch to dark theme" : "Switch to light theme");
    if (label) label.textContent = isLight ? "Dark" : "Light";
    if (sun) sun.style.display = isLight ? "none" : "block";
    if (moon) moon.style.display = isLight ? "block" : "none";
  }

  function setTheme(theme) {
    root.setAttribute("data-theme", theme);
    try {
      localStorage.setItem(STORAGE_KEY, theme);
    } catch (_) {}
    renderButton(theme);
  }

  renderButton(currentTheme());

  if (btn) {
    btn.addEventListener("click", function () {
      setTheme(currentTheme() === "light" ? "dark" : "light");
    });
  }
})();
