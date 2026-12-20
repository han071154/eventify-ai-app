const express = require('express');
const router = express.Router();
const aiController = require('../controllers/aiController');
const authMiddleware = require('../middlewares/authMiddleware');

router.post('/suggest', authMiddleware, aiController.suggestPackage);
router.post('/timeline', authMiddleware, aiController.generateTimeline);
router.post('/generate-timeline', authMiddleware, aiController.generateTimeline);

module.exports = router;
