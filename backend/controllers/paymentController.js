const { getSupabase } = require('../config/supabase');
const { getPayOS } = require('../config/payos');

exports.createQrPayment = async (req, res, next) => {
  try {
    const { orderId } = req.body;
    if (!orderId) {
      return res.status(400).json({ message: 'Thiếu orderId để tạo mã thanh toán.' });
    }

    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('*')
      .eq('id', orderId)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Không có quyền thanh toán đơn hàng này.' });
    }

    const payableAmount = Math.round(Number(order.paid_amount || order.total_amount));

    if (order.status === 'paid') {
      return res.json({
        message: 'Đơn hàng đã được thanh toán.',
        orderId: order.id,
        orderCode: order.order_code,
        amount: payableAmount,
        status: order.status,
        qrCode: order.qr_code,
        checkoutUrl: order.checkout_url,
      });
    }

    const payos = getPayOS();
    const clientUrl = process.env.CLIENT_URL || 'http://localhost:3000';
    const paymentData = {
      orderCode: Number(order.order_code),
      amount: payableAmount,
      description: `Eventify ${order.order_code}`,
      returnUrl: `${clientUrl}/payment-success?orderId=${order.id}`,
      cancelUrl: `${clientUrl}/payment-cancel?orderId=${order.id}`,
    };

    const paymentLinkRes = await payos.createPaymentLink(paymentData);

    await supabase
      .from('orders')
      .update({
        qr_code: paymentLinkRes.qrCode,
        checkout_url: paymentLinkRes.checkoutUrl,
        updated_at: new Date().toISOString(),
      })
      .eq('id', order.id);

    return res.json({
      orderId: order.id,
      orderCode: Number(order.order_code),
      amount: payableAmount,
      status: order.status,
      qrCode: paymentLinkRes.qrCode,
      checkoutUrl: paymentLinkRes.checkoutUrl,
    });
  } catch (err) {
    return next(err);
  }
};

exports.handleWebhook = async (req, res, next) => {
  try {
    const payos = getPayOS();
    const webhookData = payos.verifyPaymentWebhookData(req.body);

    if (webhookData && webhookData.orderCode) {
      const supabase = getSupabase();
      await supabase
        .from('orders')
        .update({
          status: 'paid',
          updated_at: new Date().toISOString(),
        })
        .eq('order_code', webhookData.orderCode);
    }

    return res.json({ success: true });
  } catch (err) {
    return res.status(400).json({ success: false, message: err.message });
  }
};

exports.getPaymentStatus = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('id, user_id, order_code, status, total_amount, paid_amount')
      .eq('id', req.params.orderId)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Không có quyền truy cập.' });
    }

    let currentStatus = order.status;

    if (currentStatus === 'pending' && process.env.PAYOS_CLIENT_ID) {
      try {
        const payos = getPayOS();
        const info = await payos.getPaymentLinkInformation(Number(order.order_code));
        if (info && info.status === 'PAID') {
          currentStatus = 'paid';
          await supabase
            .from('orders')
            .update({ status: 'paid', updated_at: new Date().toISOString() })
            .eq('id', order.id);
        }
      } catch (_) {
        // Bỏ qua nếu PayOS chưa có giao dịch hoặc lỗi mạng tạm thời
      }
    }

    return res.json({
      orderId: order.id,
      orderCode: order.order_code,
      status: currentStatus,
      amount: Number(order.paid_amount || order.total_amount),
    });
  } catch (err) {
    return next(err);
  }
};
