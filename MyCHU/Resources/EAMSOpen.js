
(function () {
  if (window.__mychuCourseTableRequested === true) {
    return true;
  }

  var links = document.querySelectorAll('a[href]');
  for (var i = 0; i < links.length; i++) {
    var href = String(links[i].getAttribute('href') || '');
    if (!/(^|\/)courseTableForStd\.action(?:[?#]|$)/.test(href)) {
      continue;
    }

    window.__mychuCourseTableRequested = true;
    links[i].click();
    return true;
  }
  return false;
})();
