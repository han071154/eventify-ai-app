const express = require('express');
const router = express.Router();
const orderController = require('../controllers/orderController');
const authMiddleware = require('../middlewares/authMiddleware');
const roleMiddleware = require('../middlewares/roleMiddleware');
const upload = require('../middlewares/uploadMiddleware');

// Customer routes
router.post('/', authMiddleware, orderController.createOrder);
router.get('/my', authMiddleware, orderController.getMyOrders);
router.get('/vouchers/active', authMiddleware, orderController.getActiveVouchers);
router.post('/vouchers/validate', authMiddleware, orderController.validateVoucher);
router.post('/:id/final-payment', authMiddleware, orderController.createOrConfirmFinalPayment);
router.post('/:id/cancel', authMiddleware, orderController.cancelOrder);
router.post('/:id/review', authMiddleware, orderController.submitReview);

// Checklist & Notes (shared access checked in controller)
router.get('/:id/checklist', authMiddleware, orderController.getOrderChecklist);
router.get('/:id/notes', authMiddleware, orderController.getOrderNotes);
router.post('/:id/notes', authMiddleware, orderController.addOrderNote);

// Staff routes
router.get(
  '/staff/assigned',
  authMiddleware,
  roleMiddleware('staff', 'admin'),
  orderController.getAssignedOrders
);
router.patch(
  '/:id/progress',
  authMiddleware,
  roleMiddleware('staff', 'admin'),
  upload.single('proof'),
  orderController.updateStaffProgress
);

// Admin routes
router.get('/all', authMiddleware, roleMiddleware('admin'), orderController.getAllOrders);
router.get('/stats/revenue', authMiddleware, roleMiddleware('admin'), orderController.getRevenueStats);
router.get('/reviews/all', authMiddleware, roleMiddleware('admin'), orderController.getAllReviews);
router.post('/vouchers', authMiddleware, roleMiddleware('admin'), orderController.createVoucher);
router.delete('/vouchers/:id', authMiddleware, roleMiddleware('admin'), orderController.deleteVoucher);
router.patch('/:id/assign', authMiddleware, roleMiddleware('admin'), orderController.assignStaff);
router.patch('/:id/status', authMiddleware, roleMiddleware('admin'), orderController.updateOrderStatus);
router.patch('/:id/refund', authMiddleware, roleMiddleware('admin'), orderController.reviewRefundRequest);

// Shared detail route
router.get('/:id', authMiddleware, orderController.getOrderById);

module.exports = router;
