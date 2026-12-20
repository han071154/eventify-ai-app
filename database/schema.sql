-- ============================================================================
-- Eventify AI - PostgreSQL Schema for Supabase (3 Roles: customer, staff, admin)
-- 2-Stage Payment Lifecycle + Order Checklists + Order Notes
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Bảng người dùng (Customer, Staff, Admin)
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name VARCHAR(120) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    phone VARCHAR(20),
    role VARCHAR(20) NOT NULL DEFAULT 'customer' CHECK (role IN ('customer', 'staff', 'admin')),
    avatar_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Bảng gói sự kiện mẫu
CREATE TABLE IF NOT EXISTS event_packages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(150) NOT NULL,
    category VARCHAR(80) NOT NULL,
    description TEXT,
    base_price NUMERIC(14, 0) NOT NULL CHECK (base_price >= 0),
    rating NUMERIC(2, 1) NOT NULL DEFAULT 4.9,
    guest_range VARCHAR(40) NOT NULL DEFAULT '50–150 khách',
    image_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Bảng hạng mục dịch vụ lẻ
CREATE TABLE IF NOT EXISTS service_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(150) NOT NULL,
    category VARCHAR(80) NOT NULL,
    description TEXT,
    unit_price NUMERIC(14, 0) NOT NULL CHECK (unit_price >= 0),
    unit VARCHAR(40) NOT NULL DEFAULT 'gói',
    image_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Bảng liên kết gói sự kiện và các hạng mục mặc định
CREATE TABLE IF NOT EXISTS package_items (
    package_id UUID NOT NULL REFERENCES event_packages(id) ON DELETE CASCADE,
    item_id UUID NOT NULL REFERENCES service_items(id) ON DELETE CASCADE,
    quantity INT NOT NULL DEFAULT 1 CHECK (quantity > 0),
    PRIMARY KEY (package_id, item_id)
);

-- 5. Bảng mã giảm giá (Voucher)
CREATE TABLE IF NOT EXISTS vouchers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(40) UNIQUE NOT NULL,
    discount_percent INT NOT NULL CHECK (discount_percent BETWEEN 1 AND 100),
    max_discount NUMERIC(14, 0) NOT NULL DEFAULT 2000000,
    expires_at TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Bảng đơn đặt dịch vụ (6 trạng thái khép kín)
CREATE TABLE IF NOT EXISTS orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_code BIGINT UNIQUE NOT NULL,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    package_id UUID REFERENCES event_packages(id) ON DELETE SET NULL,
    staff_id UUID REFERENCES users(id) ON DELETE SET NULL,
    event_date DATE NOT NULL,
    event_time VARCHAR(20) DEFAULT '18:00',
    event_location TEXT NOT NULL,
    guest_count INT NOT NULL DEFAULT 50 CHECK (guest_count > 0),
    notes TEXT,
    voucher_code VARCHAR(40),
    discount_amount NUMERIC(14, 0) NOT NULL DEFAULT 0,
    total_amount NUMERIC(14, 0) NOT NULL CHECK (total_amount >= 0),
    payment_type VARCHAR(20) NOT NULL DEFAULT 'deposit_30' CHECK (payment_type IN ('deposit_30', 'full_100')),
    deposit_amount NUMERIC(14, 0) NOT NULL DEFAULT 0 CHECK (deposit_amount >= 0),
    paid_amount NUMERIC(14, 0) NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
    remaining_amount NUMERIC(14, 0) NOT NULL DEFAULT 0 CHECK (remaining_amount >= 0),
    status VARCHAR(30) NOT NULL DEFAULT 'pending_deposit' CHECK (
        status IN (
            'pending_deposit',
            'deposited',
            'in_progress',
            'waiting_final_payment',
            'completed',
            'cancelled'
        )
    ),
    progress_step INT NOT NULL DEFAULT 0 CHECK (progress_step BETWEEN 0 AND 5),
    proof_images TEXT[] NOT NULL DEFAULT '{}',
    cancel_reason TEXT,
    refund_status VARCHAR(25) NOT NULL DEFAULT 'none' CHECK (
        refund_status IN ('none', 'pending_refund', 'refunded_50', 'no_refund', 'rejected')
    ),
    refund_amount NUMERIC(14, 0) NOT NULL DEFAULT 0,
    qr_code TEXT,
    checkout_url TEXT,
    final_qr_code TEXT,
    final_checkout_url TEXT,
    final_order_code BIGINT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Bảng chi tiết hạng mục trong đơn hàng
CREATE TABLE IF NOT EXISTS order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    item_id UUID REFERENCES service_items(id) ON DELETE SET NULL,
    item_name VARCHAR(150) NOT NULL,
    quantity INT NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price NUMERIC(14, 0) NOT NULL CHECK (unit_price >= 0)
);

-- 8. Bảng checklist 5 bước và ảnh nghiệm thu của Staff
CREATE TABLE IF NOT EXISTS order_checklists (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    step_number INT NOT NULL CHECK (step_number BETWEEN 1 AND 5),
    title VARCHAR(150) NOT NULL,
    is_done BOOLEAN NOT NULL DEFAULT FALSE,
    proof_image_url TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (order_id, step_number)
);

-- 9. Bảng trao đổi nhanh / nhật ký yêu cầu giữa Customer và Staff theo đơn hàng
CREATE TABLE IF NOT EXISTS order_notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Bảng đánh giá sao sau sự kiện
CREATE TABLE IF NOT EXISTS reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID UNIQUE NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    package_id UUID REFERENCES event_packages(id) ON DELETE SET NULL,
    rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 11. Bảng gói yêu thích
CREATE TABLE IF NOT EXISTS favorites (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    package_id UUID NOT NULL REFERENCES event_packages(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, package_id)
);

-- ============================================================================
-- Migration an toàn nếu DB đã tồn tại từ bản cũ
-- ============================================================================
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check;
ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('customer', 'staff', 'admin'));

ALTER TABLE event_packages ADD COLUMN IF NOT EXISTS rating NUMERIC(2, 1) NOT NULL DEFAULT 4.9;
ALTER TABLE event_packages ADD COLUMN IF NOT EXISTS guest_range VARCHAR(40) NOT NULL DEFAULT '50–150 khách';

ALTER TABLE orders ADD COLUMN IF NOT EXISTS staff_id UUID REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS voucher_code VARCHAR(40);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(14, 0) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS deposit_amount NUMERIC(14, 0) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS paid_amount NUMERIC(14, 0) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS remaining_amount NUMERIC(14, 0) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS progress_step INT NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS proof_images TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cancel_reason TEXT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS refund_status VARCHAR(25) NOT NULL DEFAULT 'none';
ALTER TABLE orders ADD COLUMN IF NOT EXISTS refund_amount NUMERIC(14, 0) NOT NULL DEFAULT 0;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS final_qr_code TEXT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS final_checkout_url TEXT;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS final_order_code BIGINT;

-- Chuẩn hóa dữ liệu status cũ sang 6 trạng thái mới
UPDATE orders SET status = 'pending_deposit' WHERE status = 'pending';
UPDATE orders SET status = 'deposited' WHERE status IN ('paid', 'confirmed');
UPDATE orders SET remaining_amount = GREATEST(0, total_amount - paid_amount) WHERE remaining_amount = 0 AND status != 'completed';

ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE orders ALTER COLUMN status TYPE VARCHAR(30);
ALTER TABLE orders ADD CONSTRAINT orders_status_check CHECK (
    status IN ('pending_deposit', 'deposited', 'in_progress', 'waiting_final_payment', 'completed', 'cancelled')
);

ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_refund_status_check;
ALTER TABLE orders ALTER COLUMN refund_status TYPE VARCHAR(25);
ALTER TABLE orders ADD CONSTRAINT orders_refund_status_check CHECK (
    refund_status IN ('none', 'pending_refund', 'refunded_50', 'no_refund', 'rejected')
);

-- Đồng bộ mô tả gói mẫu Gói Sinh Nhật Lung Linh (50–150 khách)
UPDATE event_packages
SET description = 'Trọn gói trang trí backdrop, âm thanh chuyên nghiệp và MC hoạt náo cho tiệc 50–150 khách',
    guest_range = '50–150 khách'
WHERE id = '22222222-2222-2222-2222-222222222201';

-- Indexes tối ưu truy vấn
CREATE INDEX IF NOT EXISTS idx_packages_category ON event_packages(category);
CREATE INDEX IF NOT EXISTS idx_items_category ON service_items(category);
CREATE INDEX IF NOT EXISTS idx_orders_user_id ON orders(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_staff_id ON orders(staff_id);
CREATE INDEX IF NOT EXISTS idx_orders_event_date ON orders(event_date);
CREATE INDEX IF NOT EXISTS idx_orders_order_code ON orders(order_code);
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_checklists_order_id ON order_checklists(order_id);
CREATE INDEX IF NOT EXISTS idx_order_notes_order_id ON order_notes(order_id);

-- ============================================================================
-- Seed Data mẫu
-- ============================================================================
INSERT INTO service_items (id, name, category, description, unit_price, unit) VALUES
('11111111-1111-1111-1111-111111111101', 'Âm thanh & Ánh sáng Pro', 'Âm thanh', 'Hệ thống loa công suất lớn, đèn moving head và kỹ thuật viên trực suốt sự kiện', 4500000, 'bộ'),
('11111111-1111-1111-1111-111111111102', 'Backdrop & Cổng hoa nghệ thuật', 'Trang trí', 'Thiết kế 3D theo chủ đề, in ấn và thi công hoàn thiện tại địa điểm', 3800000, 'bộ'),
('11111111-1111-1111-1111-111111111103', 'MC Song ngữ chuyên nghiệp', 'Nhân sự', 'MC dẫn chương trình linh hoạt, hoạt náo và điều phối timeline', 3000000, 'buổi'),
('11111111-1111-1111-1111-111111111104', 'Chụp ảnh & Quay phim Highlight', 'Media', '2 thợ ảnh + 1 quay phim dựng clip highlight 3 phút giao trong 48h', 5500000, 'gói'),
('11111111-1111-1111-1111-111111111105', 'Tiệc trà Teabreak cao cấp', 'Ẩm thực', 'Bánh ngọt, trái cây theo mùa, trà và cà phê phục vụ tận nơi', 120000, 'khách'),
('11111111-1111-1111-1111-111111111106', 'Màn hình LED P3 indoor (12m2)', 'Thiết bị', 'Màn hình LED độ phân giải cao kèm bộ xử lý hình ảnh', 6500000, 'ngày'),
('11111111-1111-1111-1111-111111111107', 'Bàn ghế Tiffany & Khăn phủ', 'Thiết bị', 'Bàn tròn/chữ nhật kèm 10 ghế Tiffany thắt nơ theo tone màu', 450000, 'bộ'),
('11111111-1111-1111-1111-111111111108', 'Ban nhạc Acoustic 3 thành viên', 'Giải trí', 'Guitar, Cajon và Vocal biểu diễn 2 set (90 phút)', 4000000, 'show')
ON CONFLICT (id) DO NOTHING;

INSERT INTO event_packages (id, name, category, description, base_price, rating, guest_range, image_url) VALUES
('22222222-2222-2222-2222-222222222201', 'Gói Sinh Nhật Lung Linh', 'Sinh nhật', 'Trọn gói trang trí backdrop, âm thanh chuyên nghiệp và MC hoạt náo cho tiệc 50–150 khách', 8500000, 4.9, '50–150 khách', 'https://images.unsplash.com/photo-1530103862676-de8c9debad1d?w=800'),
('22222222-2222-2222-2222-222222222202', 'Gói Hội Thảo Doanh Nghiệp', 'Hội thảo', 'Setup chuyên nghiệp với màn hình LED, âm thanh hội nghị, teabreak và media ghi hình', 19500000, 4.8, '80–150 khách', 'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=800'),
('22222222-2222-2222-2222-222222222203', 'Gói Tiệc Cưới Tinh Tế', 'Tiệc cưới', 'Không gian cưới lãng mạn với cổng hoa, âm thanh ánh sáng sân khấu, MC và quay chụp', 28000000, 5.0, '100–250 khách', 'https://images.unsplash.com/photo-1519741497674-611481863552?w=800'),
('22222222-2222-2222-2222-222222222204', 'Gói Year End Party Bùng Nổ', 'Doanh nghiệp', 'Tiệc tất niên công ty sôi động với sân khấu LED, âm thanh Pro, ban nhạc Acoustic và media', 24000000, 4.9, '80–200 khách', 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?w=800')
ON CONFLICT (id) DO NOTHING;

INSERT INTO package_items (package_id, item_id, quantity) VALUES
('22222222-2222-2222-2222-222222222201', '11111111-1111-1111-1111-111111111102', 1),
('22222222-2222-2222-2222-222222222201', '11111111-1111-1111-1111-111111111103', 1),
('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111101', 1),
('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111106', 1),
('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111104', 1),
('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111101', 1),
('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111102', 1),
('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111103', 1),
('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111104', 1),
('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111101', 1),
('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111106', 1),
('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111108', 1),
('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111104', 1)
ON CONFLICT (package_id, item_id) DO NOTHING;

INSERT INTO vouchers (code, discount_percent, max_discount, expires_at) VALUES
('EVENTIFY10', 10, 2000000, NOW() + INTERVAL '90 days'),
('VIP20', 20, 5000000, NOW() + INTERVAL '60 days')
ON CONFLICT (code) DO NOTHING;

-- Cấp quyền truy cập schema public cho các role API của Supabase
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;
