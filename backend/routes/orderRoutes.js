const express = require('express');
const router = express.Router();
const orderController = require('../controllers/orderController');
const authMiddleware = require('../middlewares/authMiddleware');
const roleMiddleware = require('../middlewares/roleMiddleware');

router.post('/', authMiddleware, orderController.createOrder);
router.get('/my', authMiddleware, orderController.getMyOrders);
router.get('/all', authMiddleware, roleMiddleware('admin'), orderController.getAllOrders);
router.get('/stats/revenue', authMiddleware, roleMiddleware('admin'), orderController.getRevenueStats);
router.get('/:id', authMiddleware, orderController.getOrderById);
router.patch('/:id/status', authMiddleware, roleMiddleware('admin'), orderController.updateOrderStatus);

module.exports = router;
