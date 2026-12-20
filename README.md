# JND Eazy Accounts — Full Cloud Accounting Suite

## Architecture (Isolated from JND Studio Cloud)
- **Mobile App (`mobile_flutter/`)**: Flutter Android/iOS app replicating legacy `EasyAccount1.1` UI (`#0987A6`, `#009688`, `#01827B`, `monospace` typography, original icons, 41 modules).
- **Backend & Super Admin (`backend/`)**: Laravel 11 REST API + Web Super Admin Panel (`/admin`), Dockerized for Render.
- **Database**: Neon PostgreSQL (`DATABASE_URL`).
- **Cloud File Storage**: Google Drive Folder `JND Easy Accounts` (`1GDC96E51ANpWqKlVnDqVNveMGG2bM8mn`).
