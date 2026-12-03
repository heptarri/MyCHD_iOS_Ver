// Inspect readiness without reading credentials or returning student records.
(() => {
  const text = (document.body?.innerText || '').replace(/\s+/g,' ');
  const password = [...document.querySelectorAll('input[type="password"]')].some(e => e.getClientRects().length > 0);
  const authentication = password || !!document.querySelector('form[action*="authserver"], form[action*="login-actions"]');
  const risk = /不要.{0,6}(频繁|过快)|请勿.{0,6}频繁|操作过于频繁|访问过于频繁/.test(text);
  const serverError = /HTTP Status (500|502|503)|系统发生错误|系统繁忙|Internal Server Error/.test(text);
  const empty = /暂无(考试|成绩|数据|记录)|没有符合条件|无符合条件|没有查询到|未查询到|无考试安排|暂无相关/.test(text);
  return JSON.stringify({authentication,risk,serverError,empty,ready:document.readyState === 'complete'});
})()
