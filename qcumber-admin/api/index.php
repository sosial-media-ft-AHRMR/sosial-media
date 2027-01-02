<?php

// Pastikan direktori penyimpanan sementara di Vercel (/tmp/storage) tersedia
$tmpDirs = [
    '/tmp/storage/app',
    '/tmp/storage/framework/cache/data',
    '/tmp/storage/framework/sessions',
    '/tmp/storage/framework/views',
    '/tmp/storage/logs',
];
foreach ($tmpDirs as $dir) {
    if (!is_dir($dir)) {
        @mkdir($dir, 0775, true);
    }
}

// Teruskan seluruh request Vercel ke entry point Laravel
require __DIR__ . '/../public/index.php';
