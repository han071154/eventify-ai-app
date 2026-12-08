const express = require('express');
const router = express.Router();
const packageController = require('../controllers/packageController');
const authMiddleware = require('../middlewares/authMiddleware');
const roleMiddleware = require('../middlewares/roleMiddleware');
const upload = require('../middlewares/uploadMiddleware');

// Public & Customer routes
router.get('/items/all', packageController.getAllServiceItems);
router.get('/favorites/my', authMiddleware, packageController.getMyFavorites);
router.post('/:id/favorite', authMiddleware, packageController.toggleFavorite);
router.get('/', packageController.getPackages);
router.get('/:id', packageController.getPackageById);

// Admin routes
router.post(
  '/',
  authMiddleware,
  roleMiddleware('admin'),
  upload.single('image'),
  packageController.createPackage
);
router.put(
  '/:id',
  authMiddleware,
  roleMiddleware('admin'),
  upload.single('image'),
  packageController.updatePackage
);
router.delete('/:id', authMiddleware, roleMiddleware('admin'), packageController.deletePackage);

router.post(
  '/items',
  authMiddleware,
  roleMiddleware('admin'),
  upload.single('image'),
  packageController.createServiceItem
);
router.put('/items/:id', authMiddleware, roleMiddleware('admin'), packageController.updateServiceItem);
router.delete('/items/:id', authMiddleware, roleMiddleware('admin'), packageController.deleteServiceItem);

module.exports = router;
