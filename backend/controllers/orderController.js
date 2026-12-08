const { getSupabase, uploadImageToStorage } = require('../config/supabase');

function generateOrderCode() {
  const tsPart = String(Date.now()).slice(-8);
  const randPart = String(Math.floor(10 + Math.random() * 89));
  return Number(`${tsPart}${randPart}`);
}

function formatOrder(o) {
  return {
    ...o,
    total_amount: Number(o.total_amount),
    discount_amount: Number(o.discount_amount || 0),
    paid_amount: Number(o.paid_amount || o.total_amount),
    progress_step: Number(o.progress_step || 0),
    proof_images: Array.isArray(o.proof_images) ? o.proof_images : [],
  };
}

exports.createOrder = async (req, res, next) => {
  try {
    const {
      package_id,
      event_date,
      event_time,
      event_location,
      guest_count,
      notes,
      payment_type,
      voucher_code,
      items,
    } = req.body;

    if (!event_date || !event_location) {
      return res.status(400).json({ message: 'Vui lòng nhập ngày và địa điểm tổ chức sự kiện.' });
    }

    const supabase = getSupabase();

    // Kiểm tra trùng lịch ekip (giới hạn tối đa 2 sự kiện active cùng ngày)
    const { count: sameDayCount, error: countErr } = await supabase
      .from('orders')
      .select('id', { count: 'exact', head: true })
      .eq('event_date', event_date)
      .neq('status', 'cancelled');

    if (countErr) throw countErr;
    if ((sameDayCount || 0) >= 2) {
      return res.status(409).json({
        message: 'Ngày này đã kín lịch ekip. Vui lòng chọn ngày tổ chức khác!',
      });
    }

    let rawTotal = 0;

    if (package_id) {
      const { data: pkg, error: pkgErr } = await supabase
        .from('event_packages')
        .select('id, base_price')
        .eq('id', package_id)
        .single();

      if (pkgErr || !pkg) {
        return res.status(404).json({ message: 'Gói sự kiện không tồn tại.' });
      }
      rawTotal += Number(pkg.base_price);
    }

    const requestedItems = Array.isArray(items) ? items : [];
    const orderItemsToInsert = [];

    if (requestedItems.length > 0) {
      const itemIds = requestedItems.map((i) => i.item_id).filter(Boolean);
      const { data: dbItems, error: itemErr } = await supabase
        .from('service_items')
        .select('id, name, unit_price')
        .in('id', itemIds);

      if (itemErr) throw itemErr;
      const itemMap = new Map((dbItems || []).map((i) => [i.id, i]));

      for (const reqItem of requestedItems) {
        const dbItem = itemMap.get(reqItem.item_id);
        if (!dbItem) continue;
        const qty = Math.max(1, Number(reqItem.quantity) || 1);
        const unitPrice = Number(dbItem.unit_price);
        rawTotal += unitPrice * qty;
        orderItemsToInsert.push({
          item_id: dbItem.id,
          item_name: dbItem.name,
          quantity: qty,
          unit_price: unitPrice,
        });
      }
    }

    if (rawTotal <= 0) {
      return res.status(400).json({ message: 'Đơn hàng phải có ít nhất một gói hoặc hạng mục dịch vụ.' });
    }

    // Áp dụng Voucher nếu có
    let discountAmount = 0;
    let appliedVoucherCode = null;
    if (voucher_code && voucher_code.trim()) {
      const code = voucher_code.trim().toUpperCase();
      const { data: voucher } = await supabase
        .from('vouchers')
        .select('*')
        .eq('code', code)
        .eq('is_active', true)
        .maybeSingle();

      if (!voucher || new Date(voucher.expires_at) < new Date()) {
        return res.status(400).json({ message: 'Mã giảm giá không hợp lệ hoặc đã hết hạn.' });
      }
      const computedDiscount = Math.round((rawTotal * Number(voucher.discount_percent)) / 100);
      discountAmount = Math.min(computedDiscount, Number(voucher.max_discount || computedDiscount));
      appliedVoucherCode = code;
    }

    const totalAmount = Math.max(10000, rawTotal - discountAmount);
    const resolvedPaymentType = payment_type === 'deposit_30' ? 'deposit_30' : 'full_100';
    const paidAmount =
      resolvedPaymentType === 'deposit_30' ? Math.round(totalAmount * 0.3) : totalAmount;

    const order_code = generateOrderCode();
    const { data: order, error: orderErr } = await supabase
      .from('orders')
      .insert({
        order_code,
        user_id: req.user.id,
        package_id: package_id || null,
        event_date,
        event_time: event_time || '18:00',
        event_location: event_location.trim(),
        guest_count: Math.max(1, Number(guest_count) || 50),
        notes: notes || null,
        voucher_code: appliedVoucherCode,
        discount_amount: discountAmount,
        total_amount: totalAmount,
        payment_type: resolvedPaymentType,
        paid_amount: paidAmount,
        status: 'pending',
        progress_step: 0,
      })
      .select()
      .single();

    if (orderErr) throw orderErr;

    if (orderItemsToInsert.length > 0) {
      const rows = orderItemsToInsert.map((row) => ({ ...row, order_id: order.id }));
      const { error: oiErr } = await supabase.from('order_items').insert(rows);
      if (oiErr) throw oiErr;
    }

    return res.status(201).json({
      message: 'Tạo đơn hàng thành công.',
      order: formatOrder(order),
    });
  } catch (err) {
    return next(err);
  }
};

exports.getMyOrders = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .select(
        `
        *,
        event_packages (id, name, image_url),
        staff:users!orders_staff_id_fkey (id, full_name, phone),
        order_items (*),
        reviews (id, rating, comment)
      `
      )
      .eq('user_id', req.user.id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({
      orders: (data || []).map(formatOrder),
    });
  } catch (err) {
    return next(err);
  }
};

// Staff: Lấy danh sách đơn hàng được phân công
exports.getAssignedOrders = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .select(
        `
        *,
        customer:users!orders_user_id_fkey (id, full_name, email, phone),
        event_packages (id, name, image_url),
        order_items (*)
      `
      )
      .eq('staff_id', req.user.id)
      .neq('status', 'cancelled')
      .order('event_date', { ascending: true });

    if (error) throw error;
    return res.json({
      orders: (data || []).map(formatOrder),
    });
  } catch (err) {
    return next(err);
  }
};

// Staff / Admin: Cập nhật tiến độ sự kiện (1..5) + ảnh nghiệm thu
exports.updateStaffProgress = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error: findErr } = await supabase
      .from('orders')
      .select('id, staff_id, progress_step, proof_images, status')
      .eq('id', req.params.id)
      .single();

    if (findErr || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (req.user.role === 'staff' && order.staff_id !== req.user.id) {
      return res.status(403).json({ message: 'Bạn không được phân công đơn hàng này.' });
    }

    const step = Number(req.body.progress_step);
    const updates = { updated_at: new Date().toISOString() };

    if (!Number.isNaN(step) && step >= 0 && step <= 5) {
      updates.progress_step = step;
      if (step === 5) {
        updates.status = 'completed';
      } else if (step >= 1 && order.status !== 'completed') {
        updates.status = 'in_progress';
      }
    }

    if (req.file) {
      const url = await uploadImageToStorage(req.file, 'proofs');
      const currentImages = Array.isArray(order.proof_images) ? order.proof_images : [];
      updates.proof_images = [...currentImages, url];
    }

    const { data: updated, error } = await supabase
      .from('orders')
      .update(updates)
      .eq('id', order.id)
      .select()
      .single();

    if (error) throw error;
    return res.json({
      message: 'Cập nhật tiến độ thành công.',
      order: formatOrder(updated),
    });
  } catch (err) {
    return next(err);
  }
};

// Admin: Lấy tất cả đơn hàng
exports.getAllOrders = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .select(
        `
        *,
        customer:users!orders_user_id_fkey (id, full_name, email, phone),
        staff:users!orders_staff_id_fkey (id, full_name, phone),
        event_packages (id, name, image_url),
        order_items (*)
      `
      )
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({
      orders: (data || []).map(formatOrder),
    });
  } catch (err) {
    return next(err);
  }
};

// Admin: Phân công nhân viên (staff) cho đơn hàng
exports.assignStaff = async (req, res, next) => {
  try {
    const { staff_id } = req.body;
    if (!staff_id) {
      return res.status(400).json({ message: 'Vui lòng chọn nhân viên phụ trách.' });
    }

    const supabase = getSupabase();
    const { data: staff } = await supabase
      .from('users')
      .select('id, role')
      .eq('id', staff_id)
      .eq('role', 'staff')
      .maybeSingle();

    if (!staff) {
      return res.status(404).json({ message: 'Nhân viên không tồn tại.' });
    }

    const { data: updated, error } = await supabase
      .from('orders')
      .update({
        staff_id,
        status: 'confirmed',
        updated_at: new Date().toISOString(),
      })
      .eq('id', req.params.id)
      .select()
      .single();

    if (error) throw error;
    return res.json({ message: 'Đã phân công nhân viên thành công.', order: formatOrder(updated) });
  } catch (err) {
    return next(err);
  }
};

// Admin: Dashboard KPIs + Biểu đồ doanh thu + Top gói
exports.getRevenueStats = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const range = req.query.range || 'month'; // week | month | year

    const [{ data: orders, error }, { count: customerCount }] = await Promise.all([
      supabase
        .from('orders')
        .select('id, status, total_amount, paid_amount, event_date, created_at, package_id, event_packages(name)')
        .order('created_at', { ascending: true }),
      supabase.from('users').select('id', { count: 'exact', head: true }).eq('role', 'customer'),
    ]);

    if (error) throw error;
    const rows = orders || [];

    const now = new Date();
    const cutoff = new Date();
    if (range === 'week') cutoff.setDate(now.getDate() - 7);
    else if (range === 'year') cutoff.setFullYear(now.getFullYear() - 1);
    else cutoff.setMonth(now.getMonth() - 1);

    let totalRevenue = 0;
    let pendingCount = 0;
    let upcomingCount = 0;
    let paidCount = 0;
    const monthlyMap = new Map();
    const pkgCountMap = new Map();

    const todayStr = now.toISOString().slice(0, 10);

    for (const row of rows) {
      if (row.status === 'pending') pendingCount += 1;
      if (['paid', 'confirmed', 'in_progress'].includes(row.status) && row.event_date >= todayStr) {
        upcomingCount += 1;
      }

      if (['paid', 'confirmed', 'in_progress', 'completed'].includes(row.status)) {
        paidCount += 1;
        const rev = Number(row.paid_amount || row.total_amount || 0);
        if (new Date(row.created_at) >= cutoff) {
          totalRevenue += rev;
        }
        const monthKey = String(row.created_at || '').slice(0, 7);
        if (monthKey) {
          monthlyMap.set(monthKey, (monthlyMap.get(monthKey) || 0) + rev);
        }
        const pkgName = row.event_packages?.name;
        if (pkgName) {
          pkgCountMap.set(pkgName, (pkgCountMap.get(pkgName) || 0) + 1);
        }
      }
    }

    const monthlyRevenue = Array.from(monthlyMap.entries())
      .slice(-6)
      .map(([month, revenue]) => ({ month, revenue }));

    const topPackages = Array.from(pkgCountMap.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, 5)
      .map(([name, count]) => ({ name, count }));

    return res.json({
      totalRevenue,
      totalOrders: rows.length,
      pendingCount,
      upcomingCount,
      totalCustomers: customerCount || 0,
      paidCount,
      monthlyRevenue,
      topPackages,
    });
  } catch (err) {
    return next(err);
  }
};

exports.getOrderById = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select(
        `
        *,
        event_packages (id, name, image_url, base_price),
        staff:users!orders_staff_id_fkey (id, full_name, phone),
        order_items (*)
      `
      )
      .eq('id', req.params.id)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }

    if (
      order.user_id !== req.user.id &&
      order.staff_id !== req.user.id &&
      req.user.role !== 'admin'
    ) {
      return res.status(403).json({ message: 'Bạn không có quyền xem đơn hàng này.' });
    }

    return res.json({ order: formatOrder(order) });
  } catch (err) {
    return next(err);
  }
};

exports.updateOrderStatus = async (req, res, next) => {
  try {
    const { status } = req.body;
    const allowed = ['pending', 'paid', 'confirmed', 'in_progress', 'completed', 'cancelled'];
    if (!allowed.includes(status)) {
      return res.status(400).json({ message: 'Trạng thái đơn hàng không hợp lệ.' });
    }

    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .update({ status, updated_at: new Date().toISOString() })
      .eq('id', req.params.id)
      .select()
      .single();

    if (error) throw error;
    return res.json({ message: 'Cập nhật trạng thái đơn hàng thành công.', order: formatOrder(data) });
  } catch (err) {
    return next(err);
  }
};

// Vouchers
exports.getActiveVouchers = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('vouchers')
      .select('*')
      .eq('is_active', true)
      .gt('expires_at', new Date().toISOString())
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({ vouchers: data || [] });
  } catch (err) {
    return next(err);
  }
};

exports.validateVoucher = async (req, res, next) => {
  try {
    const code = (req.body.code || '').trim().toUpperCase();
    const amount = Number(req.body.amount || 0);
    if (!code) return res.status(400).json({ message: 'Vui lòng nhập mã giảm giá.' });

    const supabase = getSupabase();
    const { data: voucher } = await supabase
      .from('vouchers')
      .select('*')
      .eq('code', code)
      .eq('is_active', true)
      .maybeSingle();

    if (!voucher || new Date(voucher.expires_at) < new Date()) {
      return res.status(404).json({ message: 'Mã giảm giá không hợp lệ hoặc đã hết hạn.' });
    }

    const computed = Math.round((amount * Number(voucher.discount_percent)) / 100);
    const discountAmount = Math.min(computed, Number(voucher.max_discount || computed));
    return res.json({
      voucher,
      discountAmount,
    });
  } catch (err) {
    return next(err);
  }
};

exports.createVoucher = async (req, res, next) => {
  try {
    const { code, discount_percent, max_discount, expires_at } = req.body;
    if (!code || !discount_percent || !expires_at) {
      return res.status(400).json({ message: 'Thiếu mã voucher, phần trăm giảm hoặc ngày hết hạn.' });
    }

    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('vouchers')
      .insert({
        code: code.trim().toUpperCase(),
        discount_percent: Number(discount_percent),
        max_discount: Number(max_discount || 2000000),
        expires_at,
        is_active: true,
      })
      .select()
      .single();

    if (error) throw error;
    return res.status(201).json({ message: 'Tạo mã giảm giá thành công.', voucher: data });
  } catch (err) {
    return next(err);
  }
};

exports.deleteVoucher = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { error } = await supabase
      .from('vouchers')
      .update({ is_active: false })
      .eq('id', req.params.id);

    if (error) throw error;
    return res.json({ message: 'Đã vô hiệu hóa mã giảm giá.' });
  } catch (err) {
    return next(err);
  }
};

// Reviews
exports.submitReview = async (req, res, next) => {
  try {
    const { rating, comment } = req.body;
    if (!rating || rating < 1 || rating > 5) {
      return res.status(400).json({ message: 'Vui lòng chọn số sao từ 1 đến 5.' });
    }

    const supabase = getSupabase();
    const { data: order, error: findErr } = await supabase
      .from('orders')
      .select('id, user_id, package_id, status')
      .eq('id', req.params.id)
      .single();

    if (findErr || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id) {
      return res.status(403).json({ message: 'Bạn không có quyền đánh giá đơn này.' });
    }

    const { data: review, error } = await supabase
      .from('reviews')
      .upsert(
        {
          order_id: order.id,
          user_id: req.user.id,
          package_id: order.package_id,
          rating: Number(rating),
          comment: comment || '',
        },
        { onConflict: 'order_id' }
      )
      .select()
      .single();

    if (error) throw error;
    return res.status(201).json({ message: 'Cảm ơn bạn đã đánh giá dịch vụ!', review });
  } catch (err) {
    return next(err);
  }
};

exports.getAllReviews = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('reviews')
      .select(
        `
        *,
        users (full_name, email),
        event_packages (name)
      `
      )
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({ reviews: data || [] });
  } catch (err) {
    return next(err);
  }
};
