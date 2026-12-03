// Adapted from upstream selectScheduleScript, MPL-2.0.
(function (requestedSemester) {
  var requestedKind = "std";
  if (!requestedSemester) return false;
  var kind = document.querySelector('#courseTableType');
  var target = document.querySelector(
    '#semesterCalendar_target, input[name="semester.id"]'
  );
  if (!kind || !target) return false;
  kind.value = requestedKind;
  if (kind.value !== requestedKind) return false;
  target.value = requestedSemester;
  if (typeof searchTable === 'function') {
    window.__mychuScheduleQueryPending = true;
    window.__mychuScheduleQueryError = null;
    jQuery(document).off('ajaxComplete.mychuSchedule');
    jQuery(document).on(
      'ajaxComplete.mychuSchedule',
      function (event, xhr, settings) {
        var url = String((settings && settings.url) || '');
        if (url.indexOf('courseTableForStd!courseTable.action') === -1) {
          return;
        }
        var data = settings && settings.data;
        var matches = false;
        if (typeof data === 'string') {
          matches = new URLSearchParams(data).get('setting.kind') === requestedKind;
        } else if (data && typeof data === 'object') {
          matches = String(data['setting.kind'] || '') === requestedKind;
        }
        // Ignore late replies for another semester or table kind.
        var semester;
        if (typeof data === 'string') {
          semester = new URLSearchParams(data).get('semester.id');
        } else if (data && typeof data === 'object') {
          semester = data['semester.id'];
        }
        if (semester != null && String(semester) !== String(requestedSemester)) return;
        if (matches) {
          if (xhr && (xhr.status < 200 || xhr.status >= 300)) {
            window.__mychuScheduleQueryError = '学校课表查询失败（HTTP ' + xhr.status + '），请稍后重试或打开教务网页。';
          }
          window.__mychuScheduleQueryPending = false;
        }
      }
    );
    try {
      if (typeof table0 !== 'undefined') table0 = null;
    } catch (error) {}
    var frames = document.getElementsByTagName('iframe');
    for (var i = 0; i < frames.length; i++) {
      try {
        if (typeof frames[i].contentWindow.table0 !== 'undefined') {
          frames[i].contentWindow.table0 = null;
        }
      } catch (error) {}
    }
    searchTable();
    return true;
  }
  return false;
})