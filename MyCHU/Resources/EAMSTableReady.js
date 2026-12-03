// From upstream ShuweiScheduleExtractor, MPL-2.0.

(function () {
  if (window.__mychuScheduleQueryPending === true || window.__mychuScheduleQueryError) return false;
  try {
    if (typeof table0 !== 'undefined' &&
        table0 !== null &&
        Array.isArray(table0.activities)) {
      return true;
    }
  } catch (error) {
    return false;
  }
  var frames = document.getElementsByTagName('iframe');
  for (var i = 0; i < frames.length; i++) {
    try {
      var frameTable = frames[i].contentWindow.table0;
      if (typeof frameTable !== 'undefined' &&
          frameTable !== null &&
          Array.isArray(frameTable.activities)) {
        return true;
      }
    } catch (error) {
      // Ignore cross-origin frames.
    }
  }
  return false;
})();
