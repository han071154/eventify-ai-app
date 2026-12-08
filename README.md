# Eventify AI — App Dịch vụ Sự kiện & Thanh toán (AI Gợi ý gói)

Ứng dụng đặt dịch vụ tổ chức sự kiện tích hợp **AI gợi ý gói (Google Gemini)** và **thanh toán VietQR tự động (PayOS)**.

## Cấu trúc dự án

```text
eventify-ai-app/
├── .gitignore
├── README.md
├── database/
│   └── schema.sql          # PostgreSQL schema & seed data cho Supabase
├── backend/                # Node.js + Express.js RESTful API
└── frontend/               # Flutter + Dart Mobile App
```

## 1. Thiết lập Database (Supabase)

1. Tạo một project mới trên [Supabase](https://supabase.com/).
2. Mở **SQL Editor**, copy toàn bộ nội dung file `database/schema.sql` và chạy để tạo bảng + dữ liệu mẫu.
3. Trong **Storage**, tạo một bucket công khai tên `eventify-media` (hoặc tên tương ứng với `SUPABASE_BUCKET` trong `.env`) để lưu ảnh gói sự kiện và avatar.

## 2. Chạy Backend (`backend/`)

```bash
cd backend
cp .env.example .env
# Điền đầy đủ SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, JWT_SECRET, GEMINI_API_KEY, PAYOS_*
npm install
npm run dev
```

Server mặc định chạy tại `http://localhost:5000`. Kiểm tra nhanh bằng `GET http://localhost:5000/health`.

## 3. Chạy Frontend (`frontend/`)

1. Kiểm tra `frontend/lib/config/api_config.dart`:
   - Android Emulator dùng `http://10.0.2.2:5000/api`
   - iOS Simulator / Web dùng `http://localhost:5000/api`
   - Thiết bị thật hoặc Production đổi sang IP LAN hoặc URL Render/Railway.
2. Cài đặt dependencies và chạy ứng dụng:

```bash
cd frontend
flutter pub get
flutter run
```

## 4. CI/CD (GitHub Actions)

Workflow [.github/workflows/ci-cd.yml](.github/workflows/ci-cd.yml) tự động chạy khi `push` hoặc tạo `pull_request` vào nhánh `main`:
- **Backend CI**: Kiểm tra cú pháp và smoke-test `/health`.
- **Frontend CI**: Chạy `flutter analyze`, build `app-debug.apk` và đính kèm file `.apk` trong mục **Artifacts** của GitHub Actions.
- **Backend CD**: Tự động gọi Deploy Hook khi push lên `main`. Để kích hoạt, vào **GitHub Repo → Settings → Secrets and variables → Actions** và thêm secret `RENDER_DEPLOY_HOOK_URL`.

