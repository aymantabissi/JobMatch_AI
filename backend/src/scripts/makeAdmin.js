// Gives the admin role to an existing account.
//
//   1. Sign up normally in the app (with your own strong password)
//   2. npm run make-admin -- you@example.com
//   3. Sign out / sign in again: you land on the admin dashboard
//
// There is no admin in the demo data on purpose: its password would be public.
require('dotenv').config();
const mongoose = require('mongoose');

const connectDB = require('../config/db');
const User = require('../models/User');

async function main() {
  const email = (process.argv[2] || '').trim().toLowerCase();
  if (!email) {
    console.error('Usage: npm run make-admin -- <email of an existing account>');
    process.exit(1);
  }

  await connectDB();
  const user = await User.findOne({ email });
  if (!user) {
    console.error(`No account with the email ${email}. Sign up in the app first.`);
    process.exitCode = 1;
    return;
  }

  user.role = 'admin';
  user.emailVerified = true;
  user.suspended = false;
  await user.save();
  console.log(`${user.fullName} <${user.email}> is now an admin.`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => mongoose.disconnect());
