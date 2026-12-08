const express = require('express');
const router = express.Router();
const paymentController = require('../controllers/paymentController');
const authMiddleware = require('../middlewares/authMiddleware');

router.post('/create-qr', authMiddleware, paymentController.createQrPayment);
router.post('/webhook', paymentController.handleWebhook);
router.get('/status/:orderId', authMiddleware, paymentController.getPaymentStatus);

module.exports = router;
