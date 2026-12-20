# ✨ Eventify AI — Nền tảng Đặt Dịch vụ Sự kiện & Tư vấn Gói thông minh

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-339933?style=for-the-badge&logo=nodedotjs&logoColor=white)
![Express.js](https://img.shields.io/badge/Express.js-000000?style=for-the-badge&logo=express&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![Gemini AI](https://img.shields.io/badge/Gemini_AI-8E75B2?style=for-the-badge&logo=googlegemini&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/CI%2FCD-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)

**Eventify AI** là ứng dụng di động đặt gói tổ chức sự kiện tích hợp **trợ lý AI (Google Gemini)** giúp phân tích ngân sách, gợi ý gói dịch vụ tối ưu, sinh kịch bản chương trình và **thanh toán VietQR tự động (PayOS)** theo mô hình phân quyền 3 vai trò khép kín.

---

## 🎯 Tính năng chính (Phân quyền 3 Role)

### 1. Khách hàng (`Customer`)

- **Khám phá & So sánh gói:** Tìm kiếm, lọc gói sự kiện (Sinh nhật, Tiệc cưới, Hội thảo, Doanh nghiệp), so sánh nhanh 2 gói và lưu gói yêu thích.
- **AI Gợi ý gói & Kịch bản:** Nhập loại sự kiện, ngân sách, số lượng khách và phong cách → **Gemini AI** đề xuất 2–3 phương án tối ưu kèm lý do và gợi ý timeline chương trình.
- **Tùy chỉnh linh hoạt:** Thêm/bớt hạng mục lẻ (MC, âm thanh ánh sáng, teabreak, ban nhạc...), áp dụng mã giảm giá (Voucher) và tính tổng tiền theo thời gian thực.
- **Thanh toán VietQR & Theo dõi tiến độ:** Hỗ trợ đặt cọc 30% hoặc thanh toán 100% qua PayOS, tất toán phần còn lại, theo dõi tiến độ setup trực tiếp và đánh giá sau sự kiện.

### 2. Điều phối viên (`Staff`)

- **Điều phối hiện trường:** Xem danh sách sự kiện được phân công, đếm ngược sự kiện sắp diễn ra và liên hệ nhanh với khách hàng.
- **Checklist 5 bước & Ảnh nghiệm thu:** Cập nhật từng giai đoạn (Khảo sát → Vận chuyển → Setup → Test kỹ thuật → Bàn giao) kèm ảnh thực tế để đồng bộ tiến độ sang ứng dụng khách hàng.
- **Lịch trình công tác:** Theo dõi lịch làm việc theo tháng, tránh trùng lịch sự kiện.

### 3. Quản trị viên (`Admin`)

- **Command Center (Tổng quan):** Thống kê doanh thu theo Tuần/Tháng/Năm, số đơn chờ duyệt, sự kiện sắp tới và danh sách việc cần xử lý ngay.
- **Quản lý Đơn hàng & Phân công:** Duyệt xác nhận cọc/tất toán, kiểm tra lịch trống và phân công `Staff` phụ trách từng sự kiện.
- **Quản lý Dịch vụ & Hệ thống:** CRUD gói sự kiện, hạng mục lẻ, mã giảm giá (Voucher), tài khoản người dùng và theo dõi đánh giá khách hàng.

---

## 🛠️ Công nghệ sử dụng

| Thành phần             | Công nghệ / Thư viện                                                                 |
| :--------------------- | :----------------------------------------------------------------------------------- |
| **Frontend (Mobile)**  | Flutter & Dart (`dio`, `provider`, `shared_preferences`, `google_fonts`, `fl_chart`) |
| **Backend (REST API)** | Node.js, Express.js (`jsonwebtoken`, `bcryptjs`, `@supabase/supabase-js`)            |
| **Database & Storage** | Supabase (PostgreSQL, Supabase Storage)                                              |
| **AI & Thanh toán**    | Google Gemini API (`@google/generative-ai`), PayOS VietQR (`@payos/node`)            |
| **CI/CD**              | GitHub Actions (Tự động kiểm tra Backend, `flutter analyze`, build file `.apk`)      |

---

## 📂 Cấu trúc dự án (Monorepo)

```text
eventify-ai-app/
├── .github/workflows/
│   └── ci-cd.yml             # Pipeline CI/CD tự động trên GitHub Actions
├── database/
│   └── schema.sql            # Script khởi tạo bảng & dữ liệu mẫu trên Supabase
├── backend/                  # Node.js + Express.js RESTful API
│   ├── config/               # Cấu hình Supabase, Gemini AI, PayOS
│   ├── controllers/          # Xử lý nghiệp vụ theo 3 role
│   ├── middlewares/          # Xác thực JWT & kiểm tra phân quyền
│   ├── routes/               # Định tuyến REST API
│   ├── .env.example          # Mẫu biến môi trường
│   └── server.js             # Entry point
├── frontend/                 # Ứng dụng di động Flutter + Dart
│   ├── lib/
│   │   ├── config/           # API URL & Design System (Luxury Editorial Theme)
│   │   ├── models/           # Data models
│   │   ├── providers/        # State management
│   │   ├── screens/          # Giao diện tách theo Customer / Staff / Admin
│   │   └── services/         # Dio API Client & tích hợp dịch vụ
│   └── pubspec.yaml
├── docs/
│   └── images/               # Ảnh chụp màn hình ứng dụng (Screenshots)
└── README.md
```

---

## 📸 Giao diện ứng dụng (Screenshots)

| Trang chủ | AI Gợi ý | Điều phối (Staff) | Admin Command Center |
| :---: | :---: | :---: | :---: |
| <img src="docs/images/home.jpg" width="200" alt="Trang chủ"/> | <img src="docs/images/ai-suggest.jpg" width="200" alt="AI Gợi ý"/> | <img src="docs/images/staff-schedule.jpg" width="200" alt="Staff Schedule"/> | <img src="docs/images/admin-dashboard.jpg" width="200" alt="Admin Dashboard"/> |

---

## 🌐 Live Demo & Tài khoản trải nghiệm

- **Web Demo (GitHub Pages):** `https://han071154.github.io/eventify-ai-app/`
- **Android APK:** Tải trực tiếp file `eventify-ai-debug-apk` trong tab **Actions** trên GitHub sau mỗi lần push lên `main`.
- **Thanh toán Demo VietQR:** Khi chưa gắn key PayOS thật, hệ thống tự động bật chế độ **Demo VietQR** kèm nút **Giả lập thanh toán thành công (Demo)** cho cả bước cọc 30% và tất toán 70%.

| Vai trò | Email | Mật khẩu |
| :-- | :-- | :-- |
| **Customer** (Khách hàng) | `khachhang@eventify.ai` | `Password@123` |
| **Staff** (Điều phối viên) | `staff1@eventify.ai` | `Password@123` |
| **Admin** (Quản trị viên) | `admin@eventify.ai` | `Password@123` |

> Mẹo: Trên màn hình Đăng nhập có sẵn 3 nút **Đăng nhập nhanh Demo** cho cả 3 vai trò.

---

## 🚀 Hướng dẫn Deploy (Không cần `localhost`)

1. **Backend trên Render (Free Tier):**
   - Tạo **New → Blueprint** trên Render, chọn repo này (tự động đọc `render.yaml`).
   - Điền biến môi trường: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY`.
   - Copy URL Backend (dạng `https://<ten-service>.onrender.com`).
2. **Frontend Web trên GitHub Pages & APK:**
   - Vào GitHub Repo → **Settings → Secrets and variables → Actions → Variables**, thêm:
     - `API_BASE_URL` = `https://<ten-service>.onrender.com/api`
   - (Tùy chọn) Thêm Secret `RENDER_DEPLOY_HOOK_URL` để tự động redeploy Backend khi push lên `main`.
   - Vào **Settings → Pages → Build and deployment → Source**, chọn **GitHub Actions**.
   - Push code lên `main` — GitHub Actions sẽ tự động build APK và deploy bản Web lên GitHub Pages.
