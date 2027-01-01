<?php
/**
 * POST /push_send.php
 * Mengirim Push Notification nyata ke perangkat penerima melalui FCM HTTP v1 API.
 * Aman & non-blocking: jika Service Account JSON belum dipasang, merespons sukses dengan skipped=true.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';
require_once __DIR__ . '/config/fcm_helper.php';

require_method(['POST']);

$input = get_request_data();

$targetUid = nullable_string($input['target_uid'] ?? ($input['targetUid'] ?? null));
$title = nullable_string($input['title'] ?? null);
$body = nullable_string($input['body'] ?? null);
$type = nullable_string($input['type'] ?? null) ?? 'fcm';
$targetId = nullable_string($input['target_id'] ?? ($input['targetId'] ?? null));
$actorUid = nullable_string($input['actor_uid'] ?? ($input['actorUid'] ?? null));
$chatId = nullable_string($input['chat_id'] ?? ($input['chatId'] ?? null));
$peerUid = nullable_string($input['peer_uid'] ?? ($input['peerUid'] ?? null));
$postId = nullable_string($input['post_id'] ?? ($input['postId'] ?? null));
$notifId = nullable_string($input['notif_id'] ?? ($input['notifId'] ?? null));

if ($targetUid === null || $title === null || $body === null) {
    respond(false, 'Field target_uid, title, dan body wajib diisi.', null, 400);
}

require_uid_authorization($actorUid, true);

if ($actorUid !== null && $actorUid === $targetUid) {
    respond(true, 'Notifikasi ke diri sendiri dilewati.', [
        'sent' => false,
        'skipped' => true,
        'http_code' => 0,
        'message_id' => null,
        'reason' => 'actor_uid sama dengan target_uid.',
    ]);
}

$dataPayload = [
    'type' => $type,
    'targetId' => $targetId,
    'actorUid' => $actorUid,
    'chatId' => $chatId,
    'peerUid' => $peerUid ?? $actorUid,
    'postId' => $postId,
    'notifId' => $notifId,
];

$result = qcumber_send_fcm_to_user($conn, $targetUid, $title, $body, $dataPayload);

$msg = $result['sent']
    ? 'Push notification FCM berhasil dikirim.'
    : ($result['skipped']
        ? 'Push notification dilewati: ' . ($result['reason'] ?? 'konfigurasi belum lengkap.')
        : 'Gagal mengirim push notification FCM.');

respond(true, $msg, $result);
