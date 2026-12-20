require('dotenv').config();
const bcrypt = require('bcryptjs');
const { getSupabase } = require('../config/supabase');

function mustOk(label, res) {
  if (res.error) {
    throw new Error(`[${label}] ${res.error.message}`);
  }
}

async function seed() {
  const sb = getSupabase();
  console.log('Bắt đầu nạp dữ liệu mẫu Eventify AI...');

  // Fetch existing user accounts so we attach demo orders to the user's real accounts too!
  const { data: usersInDb } = await sb.from('users').select('id, email, role');
  const uMap = new Map((usersInDb || []).map((u) => [u.email, u.id]));

  const staff1Id = uMap.get('hanhanpham02@gmail.com') || uMap.get('staff1@eventify.ai');
  const staff2Id = uMap.get('staff1@eventify.ai') || uMap.get('staff2@eventify.ai');
  const customerId = uMap.get('han061304@gmail.com') || uMap.get('khachhang@eventify.ai');

  if (!customerId || !staff1Id) {
    const passwordHash = await bcrypt.hash('Password@123', 10);
    mustOk(
      'users',
      await sb.from('users').upsert(
        [
          { id: '33333333-3333-3333-3333-333333333301', full_name: 'Quản Trị Viên Eventify', email: 'admin@eventify.ai', password_hash: passwordHash, phone: '0901000001', role: 'admin', is_active: true },
          { id: '33333333-3333-3333-3333-333333333302', full_name: 'Trần Minh Khoa', email: 'staff1@eventify.ai', password_hash: passwordHash, phone: '0902000002', role: 'staff', is_active: true },
          { id: '33333333-3333-3333-3333-333333333303', full_name: 'Nguyễn Thu Hà', email: 'staff2@eventify.ai', password_hash: passwordHash, phone: '0903000003', role: 'staff', is_active: true },
          { id: '33333333-3333-3333-3333-333333333304', full_name: 'Phạm Ngọc Hân', email: 'khachhang@eventify.ai', password_hash: passwordHash, phone: '0904000004', role: 'customer', is_active: true },
        ],
        { onConflict: 'email' }
      )
    );
  }

  const now = Date.now();
  const monthsAgo = (m) => {
    const d = new Date();
    d.setMonth(d.getMonth() - m);
    return d.toISOString();
  };
  const dateOffset = (days) => {
    const d = new Date(now + days * 86400000);
    return d.toISOString().slice(0, 10);
  };

  // All order objects MUST have the exact same keys for PostgREST bulk upsert!
  const orders = [
    {
      id: '44444444-4444-4444-4444-444444444401',
      order_code: 90010001,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222203',
      staff_id: staff1Id,
      event_date: dateOffset(-45),
      event_time: '18:00',
      event_location: 'Khách sạn Rex, Quận 1, TP.HCM',
      guest_count: 180,
      total_amount: 28000000,
      payment_type: 'deposit_30',
      deposit_amount: 8400000,
      paid_amount: 28000000,
      remaining_amount: 0,
      status: 'completed',
      progress_step: 5,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(2),
    },
    {
      id: '44444444-4444-4444-4444-444444444402',
      order_code: 90010002,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222204',
      staff_id: staff2Id,
      event_date: dateOffset(-25),
      event_time: '18:30',
      event_location: 'GEM Center, Nguyễn Bỉnh Khiêm, TP.HCM',
      guest_count: 150,
      total_amount: 24000000,
      payment_type: 'full_100',
      deposit_amount: 24000000,
      paid_amount: 24000000,
      remaining_amount: 0,
      status: 'completed',
      progress_step: 5,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(1),
    },
    {
      id: '44444444-4444-4444-4444-444444444403',
      order_code: 90010003,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222201',
      staff_id: staff1Id,
      event_date: dateOffset(-10),
      event_time: '19:00',
      event_location: 'Rooftop Landmark 81, Bình Thạnh',
      guest_count: 60,
      total_amount: 8500000,
      payment_type: 'deposit_30',
      deposit_amount: 2550000,
      paid_amount: 8500000,
      remaining_amount: 0,
      status: 'completed',
      progress_step: 5,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444404',
      order_code: 90010004,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222205',
      staff_id: staff1Id,
      event_date: dateOffset(1),
      event_time: '17:30',
      event_location: 'Thảo Điền Village, TP. Thủ Đức',
      guest_count: 200,
      total_amount: 45000000,
      payment_type: 'deposit_30',
      deposit_amount: 13500000,
      paid_amount: 13500000,
      remaining_amount: 31500000,
      status: 'waiting_final_payment',
      progress_step: 4,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444405',
      order_code: 90010005,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222207',
      staff_id: staff1Id,
      event_date: dateOffset(3),
      event_time: '09:00',
      event_location: 'White Palace Phạm Văn Đồng, TP.HCM',
      guest_count: 180,
      total_amount: 32000000,
      payment_type: 'deposit_30',
      deposit_amount: 9600000,
      paid_amount: 9600000,
      remaining_amount: 22400000,
      status: 'in_progress',
      progress_step: 2,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444406',
      order_code: 90010006,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222206',
      staff_id: staff2Id,
      event_date: dateOffset(5),
      event_time: '19:30',
      event_location: 'Chloe Gallery, Phú Mỹ Hưng, Quận 7',
      guest_count: 80,
      total_amount: 16500000,
      payment_type: 'deposit_30',
      deposit_amount: 4950000,
      paid_amount: 4950000,
      remaining_amount: 11550000,
      status: 'in_progress',
      progress_step: 3,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444407',
      order_code: 90010007,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222202',
      staff_id: null,
      event_date: dateOffset(3),
      event_time: '14:00',
      event_location: 'Pullman Saigon Centre, Quận 1',
      guest_count: 120,
      total_amount: 19500000,
      payment_type: 'deposit_30',
      deposit_amount: 5850000,
      paid_amount: 5850000,
      remaining_amount: 13650000,
      status: 'deposited',
      progress_step: 0,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444408',
      order_code: 90010008,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222208',
      staff_id: null,
      event_date: dateOffset(14),
      event_time: '18:30',
      event_location: 'Park Hyatt Saigon, Quận 1',
      guest_count: 200,
      total_amount: 38000000,
      payment_type: 'deposit_30',
      deposit_amount: 11400000,
      paid_amount: 0,
      remaining_amount: 38000000,
      status: 'pending_deposit',
      progress_step: 0,
      cancel_reason: null,
      refund_status: 'none',
      refund_amount: 0,
      created_at: monthsAgo(0),
    },
    {
      id: '44444444-4444-4444-4444-444444444409',
      order_code: 90010009,
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222210',
      staff_id: null,
      event_date: dateOffset(12),
      event_time: '19:00',
      event_location: 'Biệt thự Thảo Điền, Quận 2',
      guest_count: 40,
      total_amount: 12800000,
      payment_type: 'deposit_30',
      deposit_amount: 3840000,
      paid_amount: 3840000,
      remaining_amount: 8960000,
      status: 'deposited',
      progress_step: 0,
      cancel_reason: 'Gia đình thay đổi lịch đi công tác đột xuất',
      refund_status: 'pending_refund',
      refund_amount: 1920000,
      created_at: monthsAgo(1),
    },
  ];

  mustOk('orders', await sb.from('orders').upsert(orders, { onConflict: 'id' }));
  console.log('✓ Đã nạp 9 đơn hàng mẫu');

  const titles = [
    'Khảo sát mặt bằng',
    'Vận chuyển thiết bị',
    'Setup không gian',
    'Test âm thanh/ánh sáng',
    'Nghiệm thu & Bàn giao',
  ];
  const checklistRows = [];
  for (const [orderId, doneStep] of [
    ['44444444-4444-4444-4444-444444444404', 4],
    ['44444444-4444-4444-4444-444444444405', 2],
    ['44444444-4444-4444-4444-444444444406', 3],
  ]) {
    for (let i = 1; i <= 5; i++) {
      checklistRows.push({
        order_id: orderId,
        step_number: i,
        title: titles[i - 1],
        is_done: i <= doneStep,
      });
    }
  }
  mustOk(
    'order_checklists',
    await sb.from('order_checklists').upsert(checklistRows, { onConflict: 'order_id,step_number' })
  );
  console.log('✓ Đã nạp checklist 5 bước');

  await sb.from('order_notes').delete().eq('order_id', '44444444-4444-4444-4444-444444444405');
  mustOk(
    'order_notes',
    await sb.from('order_notes').insert([
      {
        order_id: '44444444-4444-4444-4444-444444444405',
        sender_id: customerId,
        message: 'Anh ơi giúp em thêm bảng welcome màu trắng vàng champagne nhé!',
      },
      {
        order_id: '44444444-4444-4444-4444-444444444405',
        sender_id: staff1Id,
        message: 'Dạ em đã ghi nhận và chuẩn bị xong thiết kế, chiều mai ekip sẽ gửi ảnh setup ạ.',
      },
    ])
  );
  console.log('✓ Đã nạp tin nhắn trao đổi mẫu');

  const reviews = [
    {
      order_id: '44444444-4444-4444-4444-444444444401',
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222203',
      rating: 5,
      comment: 'Không gian tiệc cưới cực kỳ sang trọng và đúng mood. Ekip hỗ trợ rất nhiệt tình!',
    },
    {
      order_id: '44444444-4444-4444-4444-444444444402',
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222204',
      rating: 5,
      comment: 'Âm thanh ánh sáng và ban nhạc Acoustic quá đỉnh, cả công ty đều khen!',
    },
    {
      order_id: '44444444-4444-4444-4444-444444444403',
      user_id: customerId,
      package_id: '22222222-2222-2222-2222-222222222201',
      rating: 4,
      comment: 'Backdrop đẹp, MC dẫn duyên. Sẽ tiếp tục đặt Eventify cho các tiệc sau.',
    },
  ];
  mustOk('reviews', await sb.from('reviews').upsert(reviews, { onConflict: 'order_id' }));
  console.log('✓ Đã nạp đánh giá sao');

  mustOk(
    'favorites',
    await sb.from('favorites').upsert(
      [
        { user_id: customerId, package_id: '22222222-2222-2222-2222-222222222205' },
        { user_id: customerId, package_id: '22222222-2222-2222-2222-222222222206' },
      ],
      { onConflict: 'user_id,package_id' }
    )
  );
  console.log('✓ Đã nạp gói yêu thích');
  console.log('\n🎉 HOÀN TẤT NẠP DỮ LIỆU MẪU THỰC TẾ!');
}

seed().catch((err) => {
  console.error('Lỗi seed:', err);
  process.exit(1);
});
