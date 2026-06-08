<?php
/**
 * RESTO SAAS — Configuration sample.
 * Copy this file to config/config.php and fill in your values.
 * config.php is git-ignored and blocked by .htaccess.
 */
return [
    'app' => [
        'name'      => 'Resto SaaS',
        'base_url'  => 'http://localhost',   // no trailing slash
        'env'       => 'local',              // local | production
        'debug'     => true,
        'timezone'  => 'UTC',
    ],
    'db' => [
        'host'    => '127.0.0.1',
        'port'    => 3306,
        'name'    => 'resto_saas',
        'user'    => 'root',
        'pass'    => '',
        'charset' => 'utf8mb4',
    ],
    'security' => [
        'csrf_token_name' => '_csrf',
        'session_name'    => 'resto_sess',
        'pepper'          => 'change-this-long-random-string',
    ],
];
