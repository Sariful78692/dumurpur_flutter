const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

exports.notifyNewLibraryBook = onDocumentCreated('library/{bookId}', (event) =>
  publishNotification(event, 'library', 'নতুন বই প্রকাশিত হয়েছে'));

exports.notifyNewNotice = onDocumentCreated('notices/{noticeId}', (event) =>
  publishNotification(event, 'notice', 'নতুন নোটিশ প্রকাশিত হয়েছে'));

exports.notifyNewContact = onDocumentCreated('contacts/{contactId}', (event) =>
  publishNotification(event, 'contact', 'নতুন যোগাযোগ তথ্য প্রকাশিত হয়েছে'));

async function publishNotification(event, type, title) {
  const data = event.data.data();
  const body = data.title || data.name || data.description || 'নতুন content প্রকাশিত হয়েছে';

  await getFirestore().collection('notifications').add({
    title,
    body,
    type,
    createdAt: FieldValue.serverTimestamp(),
  });

  await getMessaging().send({
    topic: 'darbar_updates',
    notification: { title, body },
    data: { type },
  });
}

exports.notifyNewBiography = onDocumentCreated('jiboni/{jiboniId}', (event) =>
  publishNotification(event, 'jiboni', 'New biography published'));

exports.notifyNewAbout = onDocumentCreated('about/{aboutId}', (event) =>
  publishNotification(event, 'about', 'Darbar information updated'));

exports.notifyNewBani = onDocumentCreated('quotes/{quoteId}', (event) =>
  publishNotification(event, 'bani', 'নতুন বাণী প্রকাশিত হয়েছে'));

exports.notifyNewGazal = onDocumentCreated('gazals/{gazalId}', (event) =>
  publishNotification(event, 'gazal', 'নতুন গজল প্রকাশিত হয়েছে'));
