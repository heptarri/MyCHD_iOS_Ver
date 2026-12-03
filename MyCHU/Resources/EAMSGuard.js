
(function () {
  if (window.__mychuOriginalFormSubmit) {
    window.__mychuBlockSubmit = true;
    return true;
  }
  var original = HTMLFormElement.prototype.submit;
  window.__mychuOriginalFormSubmit = original;
  HTMLFormElement.prototype.submit = function () {
    if (window.__mychuBlockSubmit === true) {
      return false;
    }
    return original.apply(this, arguments);
  };
  if (window.bg &&
      window.bg.form &&
      typeof window.bg.form.submit === 'function') {
    var originalBgSubmit = window.bg.form.submit;
    window.__mychuOriginalBgSubmit = originalBgSubmit;
    window.bg.form.submit = function (form, action, target) {
      if (window.__mychuBlockSubmit === true && !target) {
        return false;
      }
      return originalBgSubmit.apply(this, arguments);
    };
  }
  window.__mychuBlockSubmit = true;
  return true;
})();
