require('dotenv').config();
const express = require('express');
const cors = require('cors');

const authRoutes = require('./routes/authRoutes');
const packageRoutes = require('./routes/packageRoutes');
const aiRoutes = require('./routes/aiRoutes');
const orderRoutes = require('./routes/orderRoutes');
const paymentRoutes = require('./routes/paymentRoutes');
const orderController = require('./controllers/orderController');
const authMiddleware = require('./middlewares/authMiddleware');
const roleMiddleware = require('./middlewares/roleMiddleware');
const upload = require('./middlewares/uploadMiddleware');

const app = express();
const PORT = process.env.PORT || 5000;

app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    service: 'Eventify AI API',
    timestamp: new Date().toISOString(),
  });
});

app.use('/api/auth', authRoutes);
app.use('/api/packages', packageRoutes);
app.use('/api/ai', aiRoutes);
app.use('/api/orders', orderRoutes);
app.use('/api/payments', paymentRoutes);

// Dedicated Admin & Staff endpoints per specification
app.get(
  '/api/admin/staff-availability',
  authMiddleware,
  roleMiddleware('admin'),
  orderController.getStaffAvailability
);
app.patch(
  '/api/staff/orders/:id/checklist',
  authMiddleware,
  roleMiddleware('staff', 'admin'),
  upload.single('proof'),
  orderController.updateChecklistStep
);

// Global error handler
app.use((err, req, res, next) => {
  console.error('[API Error]', err);
  const statusCode = err.statusCode || 500;
  res.status(statusCode).json({
    message: err.message || 'Đã xảy ra lỗi hệ thống.',
  });
});

if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Eventify AI Backend đang chạy tại http://localhost:${PORT}`);
  });
}

module.exports = app;
