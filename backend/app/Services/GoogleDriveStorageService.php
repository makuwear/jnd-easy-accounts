<?php

namespace App\Services;

use Google\Client as GoogleClient;
use Google\Service\Drive;
use Google\Service\Drive\DriveFile;
use Illuminate\Support\Facades\Storage;

class GoogleDriveStorageService
{
    private string $rootFolderId;

    public function __construct()
    {
        $this->rootFolderId = (string) config('services.google_drive.folder_id', '1GDC96E51ANpWqKlVnDqVNveMGG2bM8mn');
    }

    public function isConfigured(): bool
    {
        return ! empty(config('services.google_drive.service_account_json'))
            || (
                ! empty(config('services.google_drive.client_id'))
                && ! empty(config('services.google_drive.client_secret'))
                && ! empty(config('services.google_drive.refresh_token'))
            );
    }

    public function getClient(): ?Drive
    {
        if (! $this->isConfigured()) {
            return null;
        }

        $client = new GoogleClient();
        $client->setApplicationName('JND Eazy Accounts Cloud');
        $client->setScopes([Drive::DRIVE]);

        $saJson = config('services.google_drive.service_account_json');
        if (! empty($saJson)) {
            $decoded = json_decode($saJson, true);
            if (is_array($decoded)) {
                $client->setAuthConfig($decoded);
            } elseif (file_exists($saJson)) {
                $client->setAuthConfig($saJson);
            }
        } else {
            $client->setClientId(config('services.google_drive.client_id'));
            $client->setClientSecret(config('services.google_drive.client_secret'));
            $client->fetchAccessTokenWithRefreshToken(config('services.google_drive.refresh_token'));
        }

        return new Drive($client);
    }

    public function ensureSubfolder(string $folderName, ?string $parentId = null): ?string
    {
        $drive = $this->getClient();
        if (! $drive) {
            return null;
        }

        $currentParent = $parentId ?: $this->rootFolderId;
        foreach (array_filter(explode('/', $folderName)) as $segment) {
            $q = sprintf(
                "name = '%s' and mimeType = 'application/vnd.google-apps.folder' and '%s' in parents and trashed = false",
                addslashes($segment),
                addslashes($currentParent)
            );
            $list = $drive->files->listFiles(['q' => $q, 'fields' => 'files(id,name)']);
            if (count($list->getFiles()) > 0) {
                $currentParent = $list->getFiles()[0]->getId();
                continue;
            }

            $folderMeta = new DriveFile([
                'name' => $segment,
                'mimeType' => 'application/vnd.google-apps.folder',
                'parents' => [$currentParent],
            ]);
            $created = $drive->files->create($folderMeta, ['fields' => 'id']);
            $currentParent = $created->getId();
        }

        return $currentParent;
    }

    public function uploadContent(string $fileName, string $content, string $mimeType, string $subfolder = 'attachments'): array
    {
        $drive = $this->getClient();
        if (! $drive) {
            $path = "drive_fallback/{$subfolder}/".uniqid('', true)."_{$fileName}";
            Storage::disk('local')->put($path, $content);

            return [
                'storage' => 'local_fallback',
                'drive_file_id' => null,
                'web_view_link' => null,
                'local_path' => $path,
            ];
        }

        $targetFolderId = $this->ensureSubfolder($subfolder) ?: $this->rootFolderId;
        $fileMeta = new DriveFile([
            'name' => $fileName,
            'parents' => [$targetFolderId],
        ]);

        $uploaded = $drive->files->create($fileMeta, [
            'data' => $content,
            'mimeType' => $mimeType,
            'uploadType' => 'multipart',
            'fields' => 'id,name,webViewLink',
        ]);

        return [
            'storage' => 'google_drive',
            'drive_file_id' => $uploaded->getId(),
            'web_view_link' => $uploaded->getWebViewLink(),
            'local_path' => null,
        ];
    }

    public function upsertContent(string $fileName, string $content, string $mimeType, string $subfolder = 'exports'): array
    {
        $drive = $this->getClient();
        if (! $drive) {
            $path = "drive_fallback/{$subfolder}/{$fileName}";
            Storage::disk('local')->put($path, $content);

            return [
                'storage' => 'local_fallback',
                'drive_file_id' => null,
                'web_view_link' => null,
                'local_path' => $path,
            ];
        }

        $targetFolderId = $this->ensureSubfolder($subfolder) ?: $this->rootFolderId;
        $q = sprintf(
            "name = '%s' and '%s' in parents and trashed = false",
            addslashes($fileName),
            addslashes($targetFolderId)
        );
        $existing = $drive->files->listFiles(['q' => $q, 'fields' => 'files(id,webViewLink)']);

        if (count($existing->getFiles()) > 0) {
            $fileId = $existing->getFiles()[0]->getId();
            $updated = $drive->files->update($fileId, new DriveFile(['name' => $fileName]), [
                'data' => $content,
                'mimeType' => $mimeType,
                'uploadType' => 'multipart',
                'fields' => 'id,name,webViewLink',
            ]);

            return [
                'storage' => 'google_drive',
                'drive_file_id' => $updated->getId(),
                'web_view_link' => $updated->getWebViewLink(),
                'local_path' => null,
            ];
        }

        $fileMeta = new DriveFile([
            'name' => $fileName,
            'parents' => [$targetFolderId],
        ]);
        $created = $drive->files->create($fileMeta, [
            'data' => $content,
            'mimeType' => $mimeType,
            'uploadType' => 'multipart',
            'fields' => 'id,name,webViewLink',
        ]);

        return [
            'storage' => 'google_drive',
            'drive_file_id' => $created->getId(),
            'web_view_link' => $created->getWebViewLink(),
            'local_path' => null,
        ];
    }

    public function downloadContent(?string $driveFileId, ?string $localPath): ?string
    {
        if ($driveFileId) {
            $drive = $this->getClient();
            if ($drive) {
                $response = $drive->files->get($driveFileId, ['alt' => 'media']);

                return $response->getBody()->getContents();
            }
        }

        if ($localPath && Storage::disk('local')->exists($localPath)) {
            return Storage::disk('local')->get($localPath);
        }

        return null;
    }

    public function deleteFile(?string $driveFileId, ?string $localPath): void
    {
        if ($driveFileId) {
            $drive = $this->getClient();
            if ($drive) {
                try {
                    $drive->files->delete($driveFileId);
                } catch (\Throwable $e) {
                }
            }
        }

        if ($localPath && Storage::disk('local')->exists($localPath)) {
            Storage::disk('local')->delete($localPath);
        }
    }
}
