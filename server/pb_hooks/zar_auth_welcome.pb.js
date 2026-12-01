/// Welcome mail after public users signup (best-effort; never blocks create).

onRecordAfterCreateSuccess((e) => {
  try {
    const mail = require(`${__hooks}/zar_mail.js`);
    const email = e.record.getString('email');
    const displayName = e.record.getString('displayName');
    mail.welcome(email, displayName);
  } catch (err) {
    console.log('zar welcome mail skipped: ' + err);
  }
}, 'users');
