const { getSupabase } = require('../config/supabase');

function generateOrderCode() {
  const tsPart = String(Date.now()).slice(-8);
  const randPart = String(Math.floor(10 + Math.random() * 89));
  return Number(`${tsPart}${randPart}`);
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
      items,
    } = req.body;

    if (!event_date || !event_location) {
      return res.status(400).json({ message: 'Vui lòng nhập ngày và địa điểm tổ chức sự kiện.' });
    }

    const supabase = getSupabase();
    let totalAmount = 0;

    if (package_id) {
      const { data: pkg, error: pkgErr } = await supabase
        .from('event_packages')
        .select('id, base_price')
        .eq('id', package_id)
        .single();

      if (pkgErr || !pkg) {
        return res.status(404).json({ message: 'Gói sự kiện không tồn tại.' });
      }
      totalAmount += Number(pkg.base_price);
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
        totalAmount += unitPrice * qty;
        orderItemsToInsert.push({
          item_id: dbItem.id,
          item_name: dbItem.name,
          quantity: qty,
          unit_price: unitPrice,
        });
      }
    }

    if (totalAmount <= 0) {
      return res.status(400).json({ message: 'Đơn hàng phải có ít nhất một gói hoặc hạng mục dịch vụ.' });
    }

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
        total_amount: totalAmount,
        payment_type: resolvedPaymentType,
        paid_amount: paidAmount,
        status: 'pending',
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
      order: {
        ...order,
        total_amount: Number(order.total_amount),
        paid_amount: Number(order.paid_amount),
      },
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
        order_items (*)
      `
      )
      .eq('user_id', req.user.id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({
      orders: (data || []).map((o) => ({
        ...o,
        total_amount: Number(o.total_amount),
        paid_amount: Number(o.paid_amount || o.total_amount),
      })),
    });
  } catch (err) {
    return next(err);
  }
};

exports.getAllOrders = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .select(
        `
        *,
        users (id, full_name, email, phone),
        event_packages (id, name, image_url),
        order_items (*)
      `
      )
      .order('created_at', { ascending: false });

    if (error) throw error;
    return res.json({
      orders: (data || []).map((o) => ({
        ...o,
        total_amount: Number(o.total_amount),
        paid_amount: Number(o.paid_amount || o.total_amount),
      })),
    });
  } catch (err) {
    return next(err);
  }
};

exports.getRevenueStats = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('orders')
      .select('id, status, total_amount, paid_amount, created_at')
      .order('created_at', { ascending: true });

    if (error) throw error;
    const rows = data || [];

    let totalRevenue = 0;
    let pendingCount = 0;
    let paidCount = 0;
    const monthlyMap = new Map();

    for (const row of rows) {
      if (row.status === 'pending') pendingCount += 1;
      if (row.status === 'paid' || row.status === 'completed') {
        paidCount += 1;
        const rev = Number(row.paid_amount || row.total_amount || 0);
        totalRevenue += rev;
        const monthKey = String(row.created_at || '').slice(0, 7); // YYYY-MM
        if (monthKey) {
          monthlyMap.set(monthKey, (monthlyMap.get(monthKey) || 0) + rev);
        }
      }
    }

    const monthlyRevenue = Array.from(monthlyMap.entries())
      .slice(-6)
      .map(([month, revenue]) => ({ month, revenue }));

    return res.json({
      totalRevenue,
      totalOrders: rows.length,
      pendingCount,
      paidCount,
      monthlyRevenue,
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
        order_items (*)
      `
      )
      .eq('id', req.params.id)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }

    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Bạn không có quyền xem đơn hàng này.' });
    }

    return res.json({
      order: {
        ...order,
        total_amount: Number(order.total_amount),
        paid_amount: Number(order.paid_amount || order.total_amount),
      },
    });
  } catch (err) {
    return next(err);
  }
};

exports.updateOrderStatus = async (req, res, next) => {
  try {
    const { status } = req.body;
    const allowed = ['pending', 'paid', 'cancelled', 'completed'];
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
    return res.json({ message: 'Cập nhật trạng thái đơn hàng thành công.', order: data });
  } catch (err) {
    return next(err);
  }
};
