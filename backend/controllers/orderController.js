const { getSupabase, uploadImageToStorage } = require('../config/supabase');
const { getPayOS } = require('../config/payos');

const STANDARD_CHECKLIST_STEPS = [
  'Khảo sát mặt bằng',
  'Vận chuyển thiết bị',
  'Setup không gian',
  'Test âm thanh/ánh sáng',
  'Nghiệm thu & Bàn giao',
];

function generateOrderCode() {
  const tsPart = String(Date.now()).slice(-8);
  const randPart = String(Math.floor(10 + Math.random() * 89));
  return Number(`${tsPart}${randPart}`);
}

function formatOrder(o) {
  const total = Number(o.total_amount || 0);
  const paid = Number(o.paid_amount || 0);
  const deposit = Number(o.deposit_amount || (o.payment_type === 'deposit_30' ? Math.round(total * 0.3) : total));
  const remaining =
    o.remaining_amount !== undefined && o.remaining_amount !== null
      ? Number(o.remaining_amount)
      : Math.max(0, total - paid);

  return {
    ...o,
    total_amount: total,
    discount_amount: Number(o.discount_amount || 0),
    deposit_amount: deposit,
    paid_amount: paid,
    remaining_amount: remaining,
    refund_amount: Number(o.refund_amount || 0),
    refund_status: o.refund_status || 'none',
    progress_step: Number(o.progress_step || 0),
    proof_images: Array.isArray(o.proof_images) ? o.proof_images : [],
  };
}

async function ensureOrderChecklist(supabase, orderId, currentProgressStep = 0) {
  const { data: existing } = await supabase
    .from('order_checklists')
    .select('*')
    .eq('order_id', orderId)
    .order('step_number', { ascending: true });

  if (existing && existing.length === 5) return existing;

  const existingMap = new Map((existing || []).map((r) => [r.step_number, r]));
  const rowsToUpsert = [];
  for (let i = 1; i <= 5; i++) {
    if (!existingMap.has(i)) {
      rowsToUpsert.push({
        order_id: orderId,
        step_number: i,
        title: STANDARD_CHECKLIST_STEPS[i - 1],
        is_done: currentProgressStep >= i,
      });
    }
  }

  if (rowsToUpsert.length > 0) {
    await supabase.from('order_checklists').upsert(rowsToUpsert, {
      onConflict: 'order_id,step_number',
    });
  }

  const { data: refreshed } = await supabase
    .from('order_checklists')
    .select('*')
    .eq('order_id', orderId)
    .order('step_number', { ascending: true });

  return refreshed || [];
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

    // Kiểm tra trùng lịch ekip (tối đa 2 sự kiện active cùng ngày)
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
    const resolvedPaymentType = payment_type === 'full_100' ? 'full_100' : 'deposit_30';
    const depositAmount =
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
        deposit_amount: depositAmount,
        paid_amount: 0,
        remaining_amount: totalAmount,
        status: 'pending_deposit',
        progress_step: 0,
        refund_status: 'none',
      })
      .select()
      .single();

    if (orderErr) throw orderErr;

    if (orderItemsToInsert.length > 0) {
      const rows = orderItemsToInsert.map((row) => ({ ...row, order_id: order.id }));
      const { error: oiErr } = await supabase.from('order_items').insert(rows);
      if (oiErr) throw oiErr;
    }

    await ensureOrderChecklist(supabase, order.id, 0);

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
        staff:users!orders_staff_id_fkey (id, full_name, phone, email),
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

// POST /api/orders/:id/final-payment - Tạo mã VietQR 70% còn lại hoặc xác nhận tất toán
exports.createOrConfirmFinalPayment = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('*')
      .eq('id', req.params.id)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Bạn không có quyền tất toán đơn hàng này.' });
    }

    const total = Number(order.total_amount || 0);
    const remaining = Math.max(0, Number(order.remaining_amount || total - Number(order.paid_amount || 0)));

    if (remaining <= 0 || order.status === 'completed') {
      return res.json({
        message: 'Đơn hàng đã được tất toán 100%.',
        orderId: order.id,
        orderCode: order.final_order_code || order.order_code,
        amount: 0,
        status: 'completed',
        qrCode: order.final_qr_code,
        checkoutUrl: order.final_checkout_url,
      });
    }

    // Nếu client/admin xác nhận đã tất toán
    if (req.body && req.body.confirm === true) {
      const { data: updated, error: updErr } = await supabase
        .from('orders')
        .update({
          paid_amount: total,
          remaining_amount: 0,
          status: 'completed',
          progress_step: Math.max(Number(order.progress_step || 0), 5),
          updated_at: new Date().toISOString(),
        })
        .eq('id', order.id)
        .select()
        .single();

      if (updErr) throw updErr;
      return res.json({
        message: 'Đã xác nhận tất toán 100% đơn hàng.',
        order: formatOrder(updated),
      });
    }

    const finalOrderCode = Number(order.final_order_code || generateOrderCode());
    let qrCode = order.final_qr_code || null;
    let checkoutUrl = order.final_checkout_url || null;

    if (
      process.env.PAYOS_CLIENT_ID &&
      process.env.PAYOS_CLIENT_ID !== 'your-payos-client-id'
    ) {
      const payos = getPayOS();
      const clientUrl = process.env.CLIENT_URL || 'http://localhost:3000';
      const paymentLinkRes = await payos.createPaymentLink({
        orderCode: finalOrderCode,
        amount: Math.max(2000, Math.round(remaining)),
        description: `TatToan ${finalOrderCode}`,
        returnUrl: `${clientUrl}/payment-success?orderId=${order.id}`,
        cancelUrl: `${clientUrl}/payment-cancel?orderId=${order.id}`,
      });
      qrCode = paymentLinkRes.qrCode;
      checkoutUrl = paymentLinkRes.checkoutUrl;
    } else {
      // Fallback VietQR payload khi chưa điền PayOS keys (để test UI trên điện thoại)
      qrCode = `00020101021238540010A000000727012400069704360110EVENTIFYAI0208QRIBFTTA5303704540${Math.round(remaining)}5802VN62180814TatToan ${finalOrderCode}`;
    }

    await supabase
      .from('orders')
      .update({
        final_order_code: finalOrderCode,
        final_qr_code: qrCode,
        final_checkout_url: checkoutUrl,
        status: 'waiting_final_payment',
        updated_at: new Date().toISOString(),
      })
      .eq('id', order.id);

    return res.json({
      orderId: order.id,
      orderCode: finalOrderCode,
      amount: remaining,
      stage: 'final',
      status: 'waiting_final_payment',
      qrCode,
      checkoutUrl,
    });
  } catch (err) {
    return next(err);
  }
};

// POST /api/orders/:id/cancel - Hủy đơn hoặc gửi yêu cầu hoàn cọc
exports.cancelOrder = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { reason } = req.body || {};

    const { data: order, error } = await supabase
      .from('orders')
      .select('*')
      .eq('id', req.params.id)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Bạn không có quyền hủy đơn hàng này.' });
    }
    if (order.status === 'completed' || order.status === 'cancelled') {
      return res.status(400).json({ message: 'Không thể hủy đơn đã hoàn thành hoặc đã hủy.' });
    }

    if (order.status === 'pending_deposit') {
      const { data: updated, error: updErr } = await supabase
        .from('orders')
        .update({
          status: 'cancelled',
          cancel_reason: reason || 'Khách hủy khi chưa thanh toán cọc',
          refund_status: 'none',
          refund_amount: 0,
          updated_at: new Date().toISOString(),
        })
        .eq('id', order.id)
        .select()
        .single();
      if (updErr) throw updErr;
      return res.json({ message: 'Đã hủy đơn hàng thành công.', order: formatOrder(updated) });
    }

    // Đã cọc -> tạo yêu cầu hoàn cọc để Admin xét duyệt theo chính sách
    const today = new Date();
    const eventDate = new Date(order.event_date);
    const diffDays = Math.ceil((eventDate - today) / (1000 * 60 * 60 * 24));
    const suggestedRefund =
      diffDays >= 7 ? Math.round(Number(order.paid_amount || order.deposit_amount || 0) * 0.5) : 0;

    const { data: updated, error: updErr } = await supabase
      .from('orders')
      .update({
        cancel_reason: reason || 'Khách yêu cầu hủy sau khi đã đặt cọc',
        refund_status: 'pending_refund',
        refund_amount: suggestedRefund,
        updated_at: new Date().toISOString(),
      })
      .eq('id', order.id)
      .select()
      .single();

    if (updErr) throw updErr;
    return res.json({
      message:
        diffDays >= 7
          ? `Đã gửi yêu cầu hủy & hoàn 50% cọc (${suggestedRefund.toLocaleString('vi-VN')}₫) chờ Admin duyệt.`
          : 'Đã gửi yêu cầu hủy đơn (dưới 7 ngày trước sự kiện — không hoàn cọc theo chính sách) chờ Admin duyệt.',
      order: formatOrder(updated),
      daysUntilEvent: diffDays,
      suggestedRefund,
    });
  } catch (err) {
    return next(err);
  }
};

// PATCH /api/orders/:id/refund - Admin duyệt hủy đơn & hoàn cọc
exports.reviewRefundRequest = async (req, res, next) => {
  try {
    const { action } = req.body; // 'approve_50' | 'no_refund' | 'reject'
    const supabase = getSupabase();

    const { data: order, error } = await supabase
      .from('orders')
      .select('*')
      .eq('id', req.params.id)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }

    let updates = { updated_at: new Date().toISOString() };
    if (action === 'approve_50') {
      const refund = Math.round(Number(order.paid_amount || order.deposit_amount || 0) * 0.5);
      updates = {
        ...updates,
        status: 'cancelled',
        refund_status: 'refunded_50',
        refund_amount: refund,
      };
    } else if (action === 'no_refund') {
      updates = {
        ...updates,
        status: 'cancelled',
        refund_status: 'no_refund',
        refund_amount: 0,
      };
    } else {
      updates = {
        ...updates,
        refund_status: 'rejected',
      };
    }

    const { data: updated, error: updErr } = await supabase
      .from('orders')
      .update(updates)
      .eq('id', order.id)
      .select()
      .single();

    if (updErr) throw updErr;
    return res.json({ message: 'Đã xử lý yêu cầu hủy/hoàn cọc.', order: formatOrder(updated) });
  } catch (err) {
    return next(err);
  }
};

// Checklist 5 bước
exports.getOrderChecklist = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('id, user_id, staff_id, progress_step')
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
      return res.status(403).json({ message: 'Không có quyền xem checklist đơn này.' });
    }

    const checklist = await ensureOrderChecklist(supabase, order.id, Number(order.progress_step || 0));
    return res.json({ checklist });
  } catch (err) {
    return next(err);
  }
};

// PATCH /api/staff/orders/:id/checklist
exports.updateChecklistStep = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error: findErr } = await supabase
      .from('orders')
      .select('*')
      .eq('id', req.params.id)
      .single();

    if (findErr || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (req.user.role === 'staff' && order.staff_id !== req.user.id) {
      return res.status(403).json({ message: 'Bạn không được phân công đơn hàng này.' });
    }

    await ensureOrderChecklist(supabase, order.id, Number(order.progress_step || 0));

    const stepNumber = Number(req.body.step_number || req.body.progress_step);
    const isDone = req.body.is_done === true || req.body.is_done === 'true';

    let proofUrl = null;
    if (req.file) {
      proofUrl = await uploadImageToStorage(req.file, 'proofs');
    }

    if (!Number.isNaN(stepNumber) && stepNumber >= 1 && stepNumber <= 5) {
      const stepUpdate = {
        is_done: isDone,
        updated_at: new Date().toISOString(),
      };
      if (proofUrl) stepUpdate.proof_image_url = proofUrl;

      await supabase
        .from('order_checklists')
        .update(stepUpdate)
        .eq('order_id', order.id)
        .eq('step_number', stepNumber);
    }

    const { data: allSteps } = await supabase
      .from('order_checklists')
      .select('*')
      .eq('order_id', order.id)
      .order('step_number', { ascending: true });

    const doneCount = (allSteps || []).filter((s) => s.is_done).length;
    const step4Done = (allSteps || []).some((s) => s.step_number === 4 && s.is_done);
    const step5Done = (allSteps || []).some((s) => s.step_number === 5 && s.is_done);
    const remaining = Math.max(
      0,
      Number(order.remaining_amount ?? Number(order.total_amount || 0) - Number(order.paid_amount || 0))
    );

    let nextStatus = order.status;
    if (step5Done && remaining <= 0) {
      nextStatus = 'completed';
    } else if ((step4Done || step5Done) && remaining > 0) {
      nextStatus = 'waiting_final_payment';
    } else if (doneCount >= 1 && order.status !== 'completed') {
      nextStatus = 'in_progress';
    }

    const currentProofs = Array.isArray(order.proof_images) ? order.proof_images : [];
    const orderUpdates = {
      progress_step: doneCount,
      status: nextStatus,
      updated_at: new Date().toISOString(),
    };
    if (proofUrl) {
      orderUpdates.proof_images = [...currentProofs, proofUrl];
    }

    const { data: updatedOrder, error: updErr } = await supabase
      .from('orders')
      .update(orderUpdates)
      .eq('id', order.id)
      .select()
      .single();

    if (updErr) throw updErr;

    return res.json({
      message:
        nextStatus === 'waiting_final_payment'
          ? 'Đã mở khóa bước Tất toán 70% còn lại cho khách hàng!'
          : 'Đã cập nhật Checklist tiến độ.',
      order: formatOrder(updatedOrder),
      checklist: allSteps || [],
    });
  } catch (err) {
    return next(err);
  }
};

// Trao đổi nhanh giữa Customer và Staff (order_notes)
exports.getOrderNotes = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('id, user_id, staff_id')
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
      return res.status(403).json({ message: 'Không có quyền truy cập trao đổi đơn này.' });
    }

    const { data: notes, error: noteErr } = await supabase
      .from('order_notes')
      .select('*, sender:users!order_notes_sender_id_fkey (id, full_name, role)')
      .eq('order_id', order.id)
      .order('created_at', { ascending: true });

    if (noteErr) throw noteErr;
    return res.json({ notes: notes || [] });
  } catch (err) {
    return next(err);
  }
};

exports.addOrderNote = async (req, res, next) => {
  try {
    const message = (req.body.message || '').trim();
    if (!message) {
      return res.status(400).json({ message: 'Nội dung ghi chú không được để trống.' });
    }

    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('id, user_id, staff_id')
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
      return res.status(403).json({ message: 'Không có quyền gửi ghi chú cho đơn này.' });
    }

    const { data: note, error: insErr } = await supabase
      .from('order_notes')
      .insert({
        order_id: order.id,
        sender_id: req.user.id,
        message,
      })
      .select('*, sender:users!order_notes_sender_id_fkey (id, full_name, role)')
      .single();

    if (insErr) throw insErr;
    return res.status(201).json({ note });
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

// Giữ tương thích endpoint cũ /api/orders/:id/progress
exports.updateStaffProgress = async (req, res, next) => {
  req.body.step_number = req.body.step_number || req.body.progress_step;
  req.body.is_done = true;
  return exports.updateChecklistStep(req, res, next);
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

// GET /api/admin/staff-availability?date=YYYY-MM-DD
exports.getStaffAvailability = async (req, res, next) => {
  try {
    const date = (req.query.date || '').trim();
    const supabase = getSupabase();

    const { data: staffUsers, error: staffErr } = await supabase
      .from('users')
      .select('id, full_name, email, phone, is_active')
      .eq('role', 'staff')
      .eq('is_active', true)
      .order('full_name', { ascending: true });

    if (staffErr) throw staffErr;

    const busyMap = new Map();
    if (date) {
      const { data: busyOrders, error: orderErr } = await supabase
        .from('orders')
        .select('staff_id, order_code, event_time')
        .eq('event_date', date)
        .neq('status', 'cancelled')
        .not('staff_id', 'is', null);

      if (orderErr) throw orderErr;
      for (const bo of busyOrders || []) {
        busyMap.set(bo.staff_id, bo);
      }
    }

    const staff = (staffUsers || []).map((s) => {
      const busy = busyMap.get(s.id);
      return {
        ...s,
        is_busy: Boolean(busy),
        assigned_order_code: busy ? busy.order_code : null,
        assigned_event_time: busy ? busy.event_time : null,
      };
    });

    return res.json({ date, staff });
  } catch (err) {
    return next(err);
  }
};

// Admin: Phân công nhân viên (chống trùng lịch)
exports.assignStaff = async (req, res, next) => {
  try {
    const { staff_id } = req.body;
    if (!staff_id) {
      return res.status(400).json({ message: 'Vui lòng chọn nhân viên phụ trách.' });
    }

    const supabase = getSupabase();
    const { data: order, error: orderErr } = await supabase
      .from('orders')
      .select('id, event_date, status')
      .eq('id', req.params.id)
      .single();

    if (orderErr || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }

    const { data: staff } = await supabase
      .from('users')
      .select('id, full_name, role')
      .eq('id', staff_id)
      .eq('role', 'staff')
      .maybeSingle();

    if (!staff) {
      return res.status(404).json({ message: 'Nhân viên không tồn tại.' });
    }

    // Kiểm tra trùng lịch Staff trong ngày event_date
    const { data: conflict } = await supabase
      .from('orders')
      .select('id, order_code')
      .eq('staff_id', staff_id)
      .eq('event_date', order.event_date)
      .neq('status', 'cancelled')
      .neq('id', order.id)
      .maybeSingle();

    if (conflict) {
      return res.status(409).json({
        message: `${staff.full_name} đã có lịch đơn #${conflict.order_code} vào ngày ${order.event_date}. Vui lòng chọn nhân viên khác!`,
      });
    }

    const nextStatus = order.status === 'deposited' ? 'in_progress' : order.status;
    const { data: updated, error } = await supabase
      .from('orders')
      .update({
        staff_id,
        status: nextStatus,
        updated_at: new Date().toISOString(),
      })
      .eq('id', req.params.id)
      .select()
      .single();

    if (error) throw error;
    await ensureOrderChecklist(supabase, updated.id, Number(updated.progress_step || 0));

    return res.json({ message: 'Đã phân công nhân viên thành công.', order: formatOrder(updated) });
  } catch (err) {
    return next(err);
  }
};

// Admin: Dashboard KPIs + Biểu đồ doanh thu tách Cọc vs Hoàn tất
exports.getRevenueStats = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const range = req.query.range || 'month'; // week | month | year

    const [{ data: orders, error }, { count: customerCount }] = await Promise.all([
      supabase
        .from('orders')
        .select(
          'id, status, refund_status, staff_id, total_amount, deposit_amount, paid_amount, remaining_amount, event_date, created_at, package_id, event_packages(name)'
        )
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

    let depositRevenue = 0;
    let completedRevenue = 0;
    let pendingCount = 0;
    let unassignedCount = 0;
    let pendingRefundCount = 0;
    let upcomingCount = 0;
    let paidCount = 0;

    const bucketMap = new Map();
    const pkgCountMap = new Map();
    const todayStr = now.toISOString().slice(0, 10);

    for (const row of rows) {
      if (row.status === 'pending_deposit') pendingCount += 1;
      if (row.refund_status === 'pending_refund') pendingRefundCount += 1;
      if (row.status === 'deposited' && !row.staff_id) unassignedCount += 1;
      if (
        ['deposited', 'in_progress', 'waiting_final_payment'].includes(row.status) &&
        row.event_date >= todayStr
      ) {
        upcomingCount += 1;
      }

      if (['deposited', 'in_progress', 'waiting_final_payment', 'completed'].includes(row.status)) {
        paidCount += 1;
        const paid = Number(row.paid_amount || row.deposit_amount || 0);
        const total = Number(row.total_amount || 0);
        const createdAt = new Date(row.created_at);

        if (createdAt >= cutoff) {
          if (row.status === 'completed') {
            completedRevenue += total;
          } else {
            depositRevenue += paid;
          }
        }

        const key =
          range === 'week'
            ? String(row.created_at || '').slice(5, 10) // MM-DD
            : String(row.created_at || '').slice(0, 7); // YYYY-MM

        if (key) {
          const prev = bucketMap.get(key) || { label: key, deposit: 0, completed: 0 };
          if (row.status === 'completed') {
            prev.completed += total;
          } else {
            prev.deposit += paid;
          }
          bucketMap.set(key, prev);
        }

        const pkgName = row.event_packages?.name;
        if (pkgName) {
          pkgCountMap.set(pkgName, (pkgCountMap.get(pkgName) || 0) + 1);
        }
      }
    }

    const chartSeries = Array.from(bucketMap.values())
      .slice(-6)
      .map((item) => ({
        month: item.label,
        deposit: item.deposit,
        completed: item.completed,
        revenue: item.deposit + item.completed,
      }));

    const topPackages = Array.from(pkgCountMap.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, 5)
      .map(([name, count]) => ({ name, count }));

    return res.json({
      totalRevenue: depositRevenue + completedRevenue,
      depositRevenue,
      completedRevenue,
      totalOrders: rows.length,
      pendingCount,
      unassignedCount,
      pendingRefundCount,
      upcomingCount,
      totalCustomers: customerCount || 0,
      paidCount,
      monthlyRevenue: chartSeries,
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
        staff:users!orders_staff_id_fkey (id, full_name, phone, email),
        order_items (*),
        reviews (id, rating, comment)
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
    const allowed = [
      'pending_deposit',
      'deposited',
      'in_progress',
      'waiting_final_payment',
      'completed',
      'cancelled',
    ];
    if (!allowed.includes(status)) {
      return res.status(400).json({ message: 'Trạng thái đơn hàng không hợp lệ.' });
    }

    const supabase = getSupabase();
    const { data: existing, error: findErr } = await supabase
      .from('orders')
      .select('total_amount, deposit_amount, paid_amount, payment_type')
      .eq('id', req.params.id)
      .single();

    if (findErr || !existing) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }

    const total = Number(existing.total_amount || 0);
    const deposit = Number(
      existing.deposit_amount || (existing.payment_type === 'full_100' ? total : Math.round(total * 0.3))
    );

    const updates = { status, updated_at: new Date().toISOString() };
    if (status === 'deposited') {
      updates.paid_amount = deposit;
      updates.remaining_amount = Math.max(0, total - deposit);
    } else if (status === 'completed') {
      updates.paid_amount = total;
      updates.remaining_amount = 0;
      updates.progress_step = 5;
    }

    const { data, error } = await supabase
      .from('orders')
      .update(updates)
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
