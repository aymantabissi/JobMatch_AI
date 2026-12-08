const express = require('express');
const { downloadCv } = require('../controllers/profile.controller');

const router = express.Router();

// Opened directly by the browser (no Authorization header possible),
// so access is controlled by the signed, 5-minute token in the URL.
router.get('/cv/:token', downloadCv);

module.exports = router;
