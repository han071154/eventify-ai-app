const { getSupabase } = require('../config/supabase');
const { getPayOS } = require('../config/payos');

function generateOrderCode() {
  const tsPart = String(Date.now()).slice(-8);
  const randPart = String(Math.floor(10 + Math.random() * 89));
  return Number(`${tsPart}${randPart}`);
}

function hasRealPayOS() {
  const id = process.env.PAYOS_CLIENT_ID || '';
  const key = process.env.PAYOS_API_KEY || '';
  const checksum = process.env.PAYOS_CHECKSUM_KEY || '';
  return (
    Boolean(id && key && checksum) &&
    !id.includes('your-payos') &&
    !key.includes('your-payos') &&
    !checksum.includes('your-payos')
  );
}

function buildDemoVietQr(orderCode, amount, stage) {
  const tag = stage === 'final' ? 'TatToan' : 'Coc';
  return `00020101021238540010A000000727012400069704360110EVENTIFYAI0208QRIBFTTA5303704540${Math.round(amount)}5802VN62180814${tag} ${orderCode}`;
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
        isDemo: !hasRealPayOS(),
      });
    }

    const targetOrderCode = isFinalStage
      ? Number(order.final_order_code || generateOrderCode())
      : Number(order.order_code);

    let qrCode = null;
    let checkoutUrl = null;
    let isDemo = false;

    if (hasRealPayOS()) {
      try {
        const payos = getPayOS();
        const clientUrl = process.env.CLIENT_URL || 'http://localhost:3000';
        const paymentLinkRes = await payos.createPaymentLink({
          orderCode: targetOrderCode,
          amount: Math.max(2000, payableAmount),
          description: isFinalStage ? `TatToan ${targetOrderCode}` : `Coc ${targetOrderCode}`,
          returnUrl: `${clientUrl}/payment-success?orderId=${order.id}`,
          cancelUrl: `${clientUrl}/payment-cancel?orderId=${order.id}`,
        });
        qrCode = paymentLinkRes.qrCode;
        checkoutUrl = paymentLinkRes.checkoutUrl;
      } catch (payosErr) {
        console.warn('[PayOS Fallback -> Demo QR]:', payosErr.message);
        qrCode = buildDemoVietQr(targetOrderCode, payableAmount, isFinalStage ? 'final' : 'deposit');
        isDemo = true;
      }
    } else {
      qrCode = buildDemoVietQr(targetOrderCode, payableAmount, isFinalStage ? 'final' : 'deposit');
      isDemo = true;
    }

    const updateFields = isFinalStage
      ? {
          final_order_code: targetOrderCode,
          final_qr_code: qrCode,
          final_checkout_url: checkoutUrl,
          updated_at: new Date().toISOString(),
        }
      : {
          qr_code: qrCode,
          checkout_url: checkoutUrl,
          updated_at: new Date().toISOString(),
        };

    await supabase.from('orders').update(updateFields).eq('id', order.id);

    return res.json({
      orderId: order.id,
      orderCode: targetOrderCode,
      amount: payableAmount,
      stage: isFinalStage ? 'final' : 'deposit',
      status: order.status,
      qrCode,
      checkoutUrl,
      isDemo,
    });
  } catch (err) {
    return next(err);
  }
};

// POST /api/payments/demo-confirm/:orderId - Giả lập thanh toán thành công (Demo CV/Portfolio)
exports.demoConfirmPayment = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: order, error } = await supabase
      .from('orders')
      .select('*')
      .eq('id', req.params.orderId)
      .single();

    if (error || !order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.user_id !== req.user.id && req.user.role !== 'admin') {
      return res.status(403).json({ message: 'Bạn không có quyền xác nhận đơn hàng này.' });
    }

    const total = Number(order.total_amount || 0);
    const isFinalStage = order.status === 'waiting_final_payment';
    const isFull = order.payment_type === 'full_100';

    let updates;
    if (isFinalStage || isFull) {
      updates = {
        paid_amount: total,
        remaining_amount: 0,
        status: 'completed',
        progress_step: Math.max(Number(order.progress_step || 0), isFinalStage ? 5 : 0),
        updated_at: new Date().toISOString(),
      };
    } else {
      const deposit = Number(order.deposit_amount || Math.round(total * 0.3));
      updates = {
        paid_amount: deposit,
        remaining_amount: Math.max(0, total - deposit),
        status: 'deposited',
        updated_at: new Date().toISOString(),
      };
    }

    const { data: updated, error: updErr } = await supabase
      .from('orders')
      .update(updates)
      .eq('id', order.id)
      .select()
      .single();

    if (updErr) throw updErr;
    return res.json({
      message:
        updated.status === 'completed'
          ? 'Giả lập tất toán thành công!'
          : 'Giả lập đặt cọc 30% thành công!',
      status: updated.status,
      paidAmount: Number(updated.paid_amount || 0),
      remainingAmount: Number(updated.remaining_amount || 0),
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

    if (
      (currentStatus === 'pending_deposit' || currentStatus === 'waiting_final_payment') &&
      hasRealPayOS()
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
      } catch (_) {}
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
