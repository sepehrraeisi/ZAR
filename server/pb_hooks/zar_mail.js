/// Best-effort local Postfix mail (127.0.0.1:25). Never throws to callers.

const ZAR_MAIL_FROM = 'noreply@titangold.ir';
const ZAR_PHONE_IDENTITY_DOMAIN = 'phone.zar.local';

function zarMailIsRealRecipient(email) {
  if (typeof email !== 'string') return false;
  const trimmed = email.trim().toLowerCase();
  if (!trimmed || trimmed.indexOf('@') < 1) return false;
  if (trimmed.endsWith('@' + ZAR_PHONE_IDENTITY_DOMAIN)) return false;
  return true;
}

function zarMailSend(to, subject, body) {
  if (!zarMailIsRealRecipient(to)) {
    return false;
  }
  try {
    const script =
      'import smtplib,sys\n' +
      'from email.message import EmailMessage\n' +
      'to,frm,subject,body=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4]\n' +
      'm=EmailMessage()\n' +
      'm["From"]=frm\n' +
      'm["To"]=to\n' +
      'm["Subject"]=subject\n' +
      'm.set_content(body)\n' +
      'with smtplib.SMTP("127.0.0.1",25,timeout=20) as s:\n' +
      '    s.send_message(m)\n';
    const cmd = $os.cmd(
      'python3',
      '-c',
      script,
      String(to),
      ZAR_MAIL_FROM,
      String(subject),
      String(body),
    );
    cmd.run();
    return true;
  } catch (err) {
    console.log('zar_mail send failed: ' + err);
    return false;
  }
}

function zarMailWelcome(to, displayName) {
  const name =
    typeof displayName === 'string' && displayName.trim()
      ? displayName.trim()
      : 'کاربر';
  return zarMailSend(
    to,
    'خوش آمدید به ZAR+',
    'سلام ' +
      name +
      '،\n\nحساب شما در ZAR+ ساخته شد. از همین ایمیل و رمز عبور برای ورود استفاده کنید.\n\n— تیم ZAR+\n',
  );
}

function zarMailInvite(to, workspaceName, inviterLabel) {
  const ws =
    typeof workspaceName === 'string' && workspaceName.trim()
      ? workspaceName.trim()
      : 'یک فضای کاری';
  const who =
    typeof inviterLabel === 'string' && inviterLabel.trim()
      ? inviterLabel.trim()
      : 'یک کاربر';
  return zarMailSend(
    to,
    'دعوت به فضای کاری در ZAR+',
    'سلام،\n\n' +
      who +
      ' شما را به «' +
      ws +
      '» در ZAR+ دعوت کرده است.\n' +
      'وارد اپ شوید و دعوت را بپذیرید یا رد کنید.\n\n— تیم ZAR+\n',
  );
}

module.exports = {
  send: zarMailSend,
  welcome: zarMailWelcome,
  invite: zarMailInvite,
  isRealRecipient: zarMailIsRealRecipient,
};
