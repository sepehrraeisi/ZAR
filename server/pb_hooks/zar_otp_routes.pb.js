/// Unauthenticated phone OTP routes (Melipayamak).

routerAdd(
  'POST',
  '/api/zar/auth/otp/request',
  (e) => {
    try {
      const impl = require(`${__hooks}/zar_otp.js`);
      return impl.request(e);
    } catch (err) {
      if (err instanceof ApiError || err?.status) {
        throw err;
      }
      console.log('zar_otp request error: ' + err);
      throw new BadRequestError('OTP request failed.');
    }
  },
  $apis.bodyLimit(16 * 1024),
);

routerAdd(
  'POST',
  '/api/zar/auth/otp/verify',
  (e) => {
    try {
      const impl = require(`${__hooks}/zar_otp.js`);
      return impl.verify(e);
    } catch (err) {
      if (err instanceof ApiError || err?.status) {
        throw err;
      }
      console.log('zar_otp verify error: ' + err);
      throw new BadRequestError('OTP verify failed.');
    }
  },
  $apis.bodyLimit(16 * 1024),
);
