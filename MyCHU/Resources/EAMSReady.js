
(function () {
  try {
    if (document.readyState !== 'complete') return false;
    if (typeof jQuery !== 'function') return false;
    if (typeof bg === 'undefined' || bg === null) return false;
    if (typeof searchTable !== 'function') return false;
    if (!document.querySelector('#courseTableType')) return false;
    if (!document.querySelector('#semesterCalendar_target')) return false;
    return true;
  } catch (error) {
    return false;
  }
})();
