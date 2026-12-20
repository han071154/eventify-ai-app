const { getSupabase } = require('../config/supabase');
const { getPayOS } = require('../config/payos');

function generateOrderCode() {
  const tsPart = String(Date.now()).slice(-8);
  const randPart = String(Math.floor(10 + Math.random() * 89));
  return Number(`${tsPart}${randPart}`);
}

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

    const total = Math.round(Number(order.total_amount || 0));
    const isFinalStage = order.status === 'waiting_final_payment';
    const payableAmount = isFinalStage
      ? Math.round(Number(order.remaining_amount || 0))
      : Math.round(Number(order.deposit_amount || order.paid_amount || total));

    if (order.status === 'completed' || (order.status === 'deposited' && !isFinalStage)) {
      return res.json({
        message: 'Khoản thanh toán này đã hoàn tất.',
        orderId: order.id,
        orderCode: isFinalStage ? order.final_order_code || order.order_code : order.order_code,
        amount: payableAmount,
        stage: isFinalStage ? 'final' : 'deposit',
        status: order.status,
        qrCode: isFinalStage ? order.final_qr_code : order.qr_code,
        checkoutUrl: isFinalStage ? order.final_checkout_url : order.checkout_url,
      });
    }

    const targetOrderCode = isFinalStage
      ? Number(order.final_order_code || generateOrderCode())
      : Number(order.order_code);

    const payos = getPayOS();
    const clientUrl = process.env.CLIENT_URL || 'http://localhost:3000';
    const paymentData = {
      orderCode: targetOrderCode,
      amount: Math.max(2000, payableAmount),
      description: isFinalStage ? `TatToan ${targetOrderCode}` : `Coc ${targetOrderCode}`,
      returnUrl: `${clientUrl}/payment-success?orderId=${order.id}`,
      cancelUrl: `${clientUrl}/payment-cancel?orderId=${order.id}`,
    };

    const paymentLinkRes = await payos.createPaymentLink(paymentData);

    const updateFields = isFinalStage
      ? {
          final_order_code: targetOrderCode,
          final_qr_code: paymentLinkRes.qrCode,
          final_checkout_url: paymentLinkRes.checkoutUrl,
          updated_at: new Date().toISOString(),
        }
      : {
          qr_code: paymentLinkRes.qrCode,
          checkout_url: paymentLinkRes.checkoutUrl,
          updated_at: new Date().toISOString(),
        };

    await supabase.from('orders').update(updateFields).eq('id', order.id);

    return res.json({
      orderId: order.id,
      orderCode: targetOrderCode,
      amount: payableAmount,
      stage: isFinalStage ? 'final' : 'deposit',
      status: order.status,
      qrCode: paymentLinkRes.qrCode,
      checkoutUrl: paymentLinkRes.checkoutUrl,
    });
  } catch (err) {
    return next(err);
  }
};

exports.handleWebhook = async (req, res) => {
  try {
    const payos = getPayOS();
    const webhookData = payos.verifyPaymentWebhookData(req.body);

    if (webhookData && webhookData.orderCode) {
      const supabase = getSupabase();
      const code = Number(webhookData.orderCode);

      // Kiểm tra xem đây là mã thanh toán cọc (order_code) hay tất toán (final_order_code)
      const { data: depositOrder } = await supabase
        .from('orders')
        .select('id, total_amount, deposit_amount, payment_type')
        .eq('order_code', code)
        .maybeSingle();

      if (depositOrder) {
        const total = Number(depositOrder.total_amount || 0);
        const isFull = depositOrder.payment_type === 'full_100';
        const paidNow = isFull ? total : Number(depositOrder.deposit_amount || Math.round(total * 0.3));
        await supabase
          .from('orders')
          .update({
            paid_amount: paidNow,
            remaining_amount: Math.max(0, total - paidNow),
            status: isFull ? 'completed' : 'deposited',
            updated_at: new Date().toISOString(),
          })
          .eq('id', depositOrder.id);
      } else {
        const { data: finalOrder } = await supabase
          .from('orders')
          .select('id, total_amount')
          .eq('final_order_code', code)
          .maybeSingle();

        if (finalOrder) {
          await supabase
            .from('orders')
            .update({
              paid_amount: Number(finalOrder.total_amount || 0),
              remaining_amount: 0,
              status: 'completed',
              progress_step: 5,
              updated_at: new Date().toISOString(),
            })
            .eq('id', finalOrder.id);
        }
      }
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
      .select(
        'id, user_id, order_code, final_order_code, status, payment_type, total_amount, deposit_amount, paid_amount, remaining_amount'
      )
      .eq('id', req.params.orderId)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Không có quyền truy cập.' });
    }

    let currentStatus = order.status;
    let paidAmount = Number(order.paid_amount || 0);
    let remainingAmount = Number(order.remaining_amount || 0);

    // Đồng bộ trực tiếp với PayOS nếu đang chờ cọc hoặc chờ tất toán
    if (
      (currentStatus === 'pending_deposit' || currentStatus === 'waiting_final_payment') &&
      process.env.PAYOS_CLIENT_ID &&
      process.env.PAYOS_CLIENT_ID !== 'your-payos-client-id'
    ) {
      try {
        const payos = getPayOS();
        const codeToCheck =
          currentStatus === 'waiting_final_payment'
            ? Number(order.final_order_code || 0)
            : Number(order.order_code);

        if (codeToCheck > 0) {
          const info = await payos.getPaymentLinkInformation(codeToCheck);
          if (info && info.status === 'PAID') {
            const total = Number(order.total_amount || 0);
            if (currentStatus === 'waiting_final_payment' || order.payment_type === 'full_100') {
              currentStatus = 'completed';
              paidAmount = total;
              remainingAmount = 0;
            } else {
              currentStatus = 'deposited';
              paidAmount = Number(order.deposit_amount || Math.round(total * 0.3));
              remainingAmount = Math.max(0, total - paidAmount);
            }
            await supabase
              .from('orders')
              .update({
                status: currentStatus,
                paid_amount: paidAmount,
                remaining_amount: remainingAmount,
                updated_at: new Date().toISOString(),
              })
              .eq('id', order.id);
          }
        }
      } catch (_) {
        // Bỏ qua nếu chưa có giao dịch
      }
    }

    return res.json({
      orderId: order.id,
      orderCode: order.order_code,
      status: currentStatus,
      amount:
        currentStatus === 'waiting_final_payment'
          ? remainingAmount
          : Number(order.deposit_amount || order.total_amount),
      paidAmount,
      remainingAmount,
    });
  } catch (err) {
    return next(err);
  }
};
