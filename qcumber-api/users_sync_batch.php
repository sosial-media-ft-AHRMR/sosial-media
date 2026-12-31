<?php
/**
 * POST /users_sync_batch.php
 * Sinkronisasi massal (upsert) daftar user terdaftar dari Firebase/Firestore
 * ke tabel MySQL `users` agar otomatis terdata di Web Admin.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();
$usersInput = $input['users'] ?? null;

if (!is_array($usersInput)) {
    respond(false, 'Field users (array) wajib diisi.', null, 400);
}

$existsStmt = mysqli_prepare($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1');
$updateStmt = mysqli_prepare(
    $conn,
    'UPDATE users SET
       email = ?,
       name = COALESCE(?, name),
       username = COALESCE(?, username),
       photo_url = COALESCE(?, photo_url),
       bio = COALESCE(?, bio)
     WHERE uid = ?'
);
$updateNoEmailStmt = mysqli_prepare(
    $conn,
    'UPDATE users SET
       name = COALESCE(?, name),
       username = COALESCE(?, username),
       photo_url = COALESCE(?, photo_url),
       bio = COALESCE(?, bio)
     WHERE uid = ?'
);
$insertStmt = mysqli_prepare(
    $conn,
    'INSERT INTO users (uid, name, username, email, photo_url, bio, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?)'
);

if (!$existsStmt || !$updateStmt || !$updateNoEmailStmt || !$insertStmt) {
    server_error('users_sync_batch prepare', mysqli_error($conn));
}

$synced = 0;
$inserted = 0;
$updated = 0;
$skipped = 0;

foreach ($usersInput as $item) {
    if (!is_array($item)) {
        $skipped++;
        continue;
    }

    $uid = nullable_string($item['uid'] ?? null);
    if ($uid === null || strlen($uid) > 128) {
        $skipped++;
        continue;
    }

    $rawEmail = nullable_string($item['email'] ?? null);
    if ($rawEmail === null || !filter_var($rawEmail, FILTER_VALIDATE_EMAIL)) {
        $safeUidEmail = preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid);
        $email = substr($safeUidEmail, 0, 100) . '@qcumber.app';
    } else {
        $email = substr($rawEmail, 0, 120);
    }

    $rawName = nullable_string($item['name'] ?? null);
    $rawUsername = nullable_string($item['username'] ?? null);
    $photoUrl = nullable_string($item['photo_url'] ?? ($item['photoUrl'] ?? null));
    if (!is_safe_media_url($photoUrl)) {
        $photoUrl = null;
    }
    $bio = nullable_string($item['bio'] ?? null);

    $emailPrefix = explode('@', $email)[0];
    $insertUsername = $rawUsername !== null ? substr($rawUsername, 0, 50) : substr($emailPrefix, 0, 50);
    $insertName = $rawName !== null ? substr($rawName, 0, 100) : $insertUsername;
    $updateName = $rawName !== null ? substr($rawName, 0, 100) : null;
    $updateUsername = $rawUsername !== null ? substr($rawUsername, 0, 50) : null;

    $rawCreatedAt = nullable_string($item['created_at'] ?? ($item['createdAt'] ?? null));
    $createdAtFormatted = date('Y-m-d H:i:s');
    if ($rawCreatedAt !== null) {
        $ts = strtotime($rawCreatedAt);
        if ($ts !== false && $ts > 0) {
            $createdAtFormatted = date('Y-m-d H:i:s', $ts);
        }
    }

    mysqli_stmt_bind_param($existsStmt, 's', $uid);
    mysqli_stmt_execute($existsStmt);
    mysqli_stmt_store_result($existsStmt);
    $alreadyExists = mysqli_stmt_num_rows($existsStmt) > 0;

    if ($alreadyExists) {
        mysqli_stmt_bind_param(
            $updateStmt,
            'ssssss',
            $email,
            $updateName,
            $updateUsername,
            $photoUrl,
            $bio,
            $uid
        );
        if (!mysqli_stmt_execute($updateStmt)) {
            if (mysqli_stmt_errno($updateStmt) === 1062) {
                mysqli_stmt_bind_param(
                    $updateNoEmailStmt,
                    'sssss',
                    $updateName,
                    $updateUsername,
                    $photoUrl,
                    $bio,
                    $uid
                );
                if (mysqli_stmt_execute($updateNoEmailStmt)) {
                    $updated++;
                    $synced++;
                } else {
                    $skipped++;
                }
            } else {
                $skipped++;
            }
        } else {
            $updated++;
            $synced++;
        }
    } else {
        mysqli_stmt_bind_param(
            $insertStmt,
            'sssssss',
            $uid,
            $insertName,
            $insertUsername,
            $email,
            $photoUrl,
            $bio,
            $createdAtFormatted
        );
        if (!mysqli_stmt_execute($insertStmt)) {
            if (mysqli_stmt_errno($insertStmt) === 1062) {
                // Jika email sudah terpakai akun lain, gunakan email unik berbasis UID
                $fallbackEmail = substr(preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid), 0, 95) . '@users.qcumber.app';
                mysqli_stmt_bind_param(
                    $insertStmt,
                    'sssssss',
                    $uid,
                    $insertName,
                    $insertUsername,
                    $fallbackEmail,
                    $photoUrl,
                    $bio,
                    $createdAtFormatted
                );
                if (mysqli_stmt_execute($insertStmt)) {
                    $inserted++;
                    $synced++;
                } else {
                    $skipped++;
                }
            } else {
                $skipped++;
            }
        } else {
            $inserted++;
            $synced++;
        }
    }
}

mysqli_stmt_close($existsStmt);
mysqli_stmt_close($updateStmt);
mysqli_stmt_close($updateNoEmailStmt);
mysqli_stmt_close($insertStmt);

respond(true, 'Sinkronisasi daftar user selesai.', [
    'synced' => $synced,
    'inserted' => $inserted,
    'updated' => $updated,
    'skipped' => $skipped,
], 200);
