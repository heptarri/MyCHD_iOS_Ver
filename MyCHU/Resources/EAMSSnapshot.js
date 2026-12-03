// Adapted from MyCHU ShuweiScheduleExtractor, MPL-2.0.

(function () {
  function save2json() {
    var rawdata = undefined;
    var mode = undefined;

    function check_page_allow() {
      try {
        rawdata = table0;
        mode = "eams";
        if (window.hasOwnProperty("unitCount")) {
          rawdata.unitCount = unitCount;
        }
        return true;
      } catch (error) {
        // Continue with window.table0 lookup.
      }

      try {
        rawdata = window.table0;
        if (window.hasOwnProperty("unitCount")) {
          rawdata.unitCount = unitCount;
        }
        if (typeof rawdata !== "undefined") {
          mode = "eams";
          return true;
        }
      } catch (error) {
        // Continue with iframe lookup.
      }

      var ifrs = document.getElementsByTagName("iframe");
      for (var i = 0; i < ifrs.length; i++) {
        try {
          rawdata = ifrs[i].contentWindow.table0;
          if (ifrs[i].contentWindow.hasOwnProperty("unitCount")) {
            rawdata.unitCount = ifrs[i].contentWindow.unitCount;
          }
          if (typeof rawdata !== "undefined") {
            mode = "eams";
            return true;
          }
        } catch (error) {
          // Ignore cross-origin frames.
        }
      }
      return false;
    }

    if (!Boolean(window.$) || !check_page_allow()) {
      return null;
    }
    if (mode !== "eams") {
      return null;
    }

    rawdata["marshalContents"] = [];
    var courseJson = JSON.stringify(rawdata);
    var targetStr = "index.js');";
    var afterIndex = courseJson.indexOf(targetStr);
    if (afterIndex !== -1) {
      courseJson = courseJson.substring(afterIndex + targetStr.length);
    }
    return courseJson;
  }

  return save2json();
})();
