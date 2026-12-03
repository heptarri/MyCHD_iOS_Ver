
(function () {
  try {
  var doc = document;

  function valueOf(doc, selector) {
    var element = doc.querySelector(selector);
    return element && element.value ? String(element.value).trim() : '';
  }

  function labelOf(doc) {
    var inputs = doc.querySelectorAll('input[value]');
    for (var i = 0; i < inputs.length; i++) {
      var value = String(inputs[i].value || '').trim();
      if (value.indexOf('学年') !== -1 && value.indexOf('学期') !== -1) {
        return value;
      }
    }
    var year = valueOf(doc, '#semesterCalendar_year');
    var term = valueOf(doc, '#semesterCalendar_term');
    return (year + ' ' + term).trim();
  }

  var options = [];
  var semesterId = valueOf(doc, '#semesterCalendar_target');
  var year = valueOf(doc, '#semesterCalendar_year');
  var cells = doc.querySelectorAll('#semesterCalendar_termTb td[val]');
  for (var c = 0; c < cells.length; c++) {
    var cellId = String(cells[c].getAttribute('val') || '').trim();
    if (!cellId) continue;
    var term = String(cells[c].textContent || '').trim();
    options.push({
      id: cellId,
      label: (year && term.indexOf(year) === -1 ? year + ' ' : '') + term,
      selected: cellId === semesterId
    });
  }

  // 老版 semesterCalendar 插件只把当前学年渲染进 termTb，但会把
  // dataQuery 返回的完整学期目录存到触发插件的 input.calendar-text 上。
  if (typeof jQuery === 'function') {
    var storedSemesters = null;
    var calendarInputs = doc.querySelectorAll('input.calendar-text');
    for (var ci = 0; ci < calendarInputs.length; ci++) {
      var candidate = jQuery(calendarInputs[ci]).data('semesters');
      if (candidate && typeof candidate === 'object') {
        storedSemesters = candidate;
        break;
      }
    }
    if (!storedSemesters) {
      var legacySemesters = jQuery('#semesterCalendar_target').data('semesters');
      if (legacySemesters && typeof legacySemesters === 'object') {
        storedSemesters = legacySemesters;
      }
    }
    if (storedSemesters && typeof storedSemesters === 'object') {
      options = [];
      var storedKeys = Object.keys(storedSemesters);
      for (var sk = 0; sk < storedKeys.length; sk++) {
        var storedList = storedSemesters[storedKeys[sk]];
        if (!storedList || !storedList.length) continue;
        for (var si = 0; si < storedList.length; si++) {
          var storedItem = storedList[si];
          if (!storedItem || !storedItem.id) continue;
          var storedId = String(storedItem.id);
          var schoolYear = String(storedItem.schoolYear || '');
          var termName = String(storedItem.name || '');
          options.push({
            id: storedId,
            label: (schoolYear && termName)
                ? schoolYear + '学年第' + termName + '学期'
                : schoolYear + termName,
            selected: storedId === semesterId
          });
        }
      }
    }
  }

  var label = labelOf(doc);
  if (semesterId || options.length > 0 || label) {
    if (options.length === 0 && semesterId) {
      options.push({id: semesterId, label: label, selected: true});
    }
    return JSON.stringify({
      semesterId: semesterId,
      semesterLabel: label,
      semesters: options
    });
  }
    return null;
  } catch (error) {
    return null;
  }
})();
