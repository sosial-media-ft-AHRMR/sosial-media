<?php

namespace App\Services;

use Illuminate\Http\Request;

class QcumberMediaService
{
    public static function resolveMediaUrl(
        ?string $rawUrl,
        ?Request $request = null,
        ?string $mediaType = null,
        string|int|null $mediaId = null
    ): ?string {
        $url = trim((string) ($rawUrl ?? ''));
        if ($url === '') {
            return null;
        }

        if ($url === '__data__' || stripos($url, 'data:image/') === 0) {
            if ($mediaType !== null && $mediaId !== null && $mediaId !== '') {
                return route('admin.media', ['type' => $mediaType, 'id' => $mediaId]);
            }
            return $url === '__data__' ? null : $url;
        }

        if (preg_match('#^https?://#i', $url)) {
            $host = $request ? $request->getHttpHost() : ($_SERVER['HTTP_HOST'] ?? 'localhost');
            return preg_replace('#^(https?://)10\.0\.2\.2(?=[/:]|$)#i', '$1' . $host, $url);
        }

        $normalized = ltrim(str_replace('\\', '/', $url), '/');
        if (str_contains($normalized, '..')) {
            return null;
        }

        if (is_file(public_path($normalized))) {
            return asset($normalized);
        }

        $segments = array_map('rawurlencode', explode('/', $normalized));
        $apiBase = rtrim((string) config('qcumber.api_path', '/qcumber-api'), '/');
        return $apiBase . '/' . implode('/', $segments);
    }

    public static function formatDatetime(?string $datetime): string
    {
        if (empty($datetime)) {
            return '-';
        }
        $ts = strtotime($datetime);
        if ($ts === false) {
            return $datetime;
        }
        return date('d M Y, H:i', $ts);
    }

    public static function formatRelativeTime(?string $datetime): string
    {
        if (empty($datetime)) {
            return 'Baru-baru ini';
        }
        $ts = strtotime($datetime);
        if ($ts === false) {
            return '-';
        }
        $diff = time() - $ts;
        if ($diff < 60) {
            return 'Baru saja';
        }
        if ($diff < 3600) {
            return floor($diff / 60) . 'm';
        }
        if ($diff < 86400) {
            return floor($diff / 3600) . 'j';
        }
        if ($diff < 172800) {
            return 'Kemarin';
        }
        $days = floor($diff / 86400);
        if ($days < 30) {
            return $days . ' hari lalu';
        }
        return date('d M Y', $ts);
    }
}
