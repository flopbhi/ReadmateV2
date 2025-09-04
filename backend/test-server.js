const app = require('./src/app');
const { pool } = require('./config/database');

// Test database connection
async function testDatabaseConnection() {
  try {
    const client = await pool.connect();
    console.log('✅ Database connection test: PASSED');
    client.release();
  } catch (error) {
    console.error('❌ Database connection test: FAILED');
    console.error('Error:', error.message);
    process.exit(1);
  }
}

// Test server startup
function testServerStartup() {
  const testPort = 3001;
  const testServer = app.listen(testPort, () => {
    console.log('✅ Server startup test: PASSED');
    testServer.close();
  });

  testServer.on('error', (error) => {
    console.error('❌ Server startup test: FAILED');
    console.error('Error:', error.message);
    process.exit(1);
  });
}

// Run all tests
async function runTests() {
  console.log('🧪 Running Readmate Backend Tests...\n');
  
  await testDatabaseConnection();
  testServerStartup();
  
  console.log('\n✅ All basic tests passed!');
  console.log('\nTo start the server:');
  console.log('  npm run dev (for development)');
  console.log('  npm start (for production)');
  console.log('\nMake sure to set up your environment variables in .env file:');
  console.log('  DATABASE_URL=postgresql://username:password@localhost:5432/readmate_db');
  console.log('  JWT_SECRET=your_jwt_secret_here');
  console.log('  OPENAI_API_KEY=your_openai_api_key_here');
  console.log('  FIREBASE_PROJECT_ID=your_firebase_project_id');
  console.log('  FIREBASE_PRIVATE_KEY=your_firebase_private_key');
  console.log('  FIREBASE_CLIENT_EMAIL=your_firebase_client_email');
  console.log('  STORAGE_BUCKET=your_firebase_storage_bucket');
}

runTests().catch(console.error);