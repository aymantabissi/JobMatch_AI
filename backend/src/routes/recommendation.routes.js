const express = require('express');

const { getRecommendations } = require('../controllers/recommendation.controller');
const { protect, authorize } = require('../middleware/auth.middleware');

const router = express.Router();

router.get('/', protect, authorize('candidate'), getRecommendations);

module.exports = router;
