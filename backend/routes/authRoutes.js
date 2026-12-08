const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const authMiddleware = require('../middlewares/authMiddleware');
const roleMiddleware = require('../middlewares/roleMiddleware');
const upload = require('../middlewares/uploadMiddleware');

router.post('/register', authController.register);
router.post('/login', authController.login);
router.post('/google', authController.googleLogin);
router.get('/profile', authMiddleware, authController.getProfile);
router.put('/profile', authMiddleware, upload.single('avatar'), authController.updateProfile);

// Admin user management
router.get('/users', authMiddleware, roleMiddleware('admin'), authController.listUsers);
router.post('/staff', authMiddleware, roleMiddleware('admin'), authController.createStaff);
router.patch('/users/:id/toggle', authMiddleware, roleMiddleware('admin'), authController.toggleUserActive);

module.exports = router;
