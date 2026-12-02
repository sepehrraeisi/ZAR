/// Period lock routes (owner only).

routerAdd(
  'POST',
  '/api/zar/period/lock',
  (e) => {
    const period = require(`${__hooks}/zar_period.js`);
    return period.lock(e);
  },
  $apis.requireAuth('users'),
  $apis.bodyLimit(64 * 1024),
);
