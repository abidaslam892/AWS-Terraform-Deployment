/**
 * AWS Lambda function for API processing
 * This function handles various API operations for the Amazon Cloud Project
 * Note: Using a basic implementation without AWS SDK for now
 */
exports.handler = async (event, context) => {
    // Set up response headers for CORS
    const headers = {
        'Content-Type': 'application/json',
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token',
        'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS'
    };

    try {
        // Parse the incoming request
        const httpMethod = event.httpMethod;
        const path = event.path;
        const queryStringParameters = event.queryStringParameters || {};
        const body = event.body ? JSON.parse(event.body) : {};

        console.log(`Processing ${httpMethod} request to ${path}`);
        console.log('Query parameters:', queryStringParameters);
        console.log('Request body:', body);

        // Handle OPTIONS requests for CORS preflight
        if (httpMethod === 'OPTIONS') {
            return {
                statusCode: 200,
                headers,
                body: JSON.stringify({ message: 'CORS preflight successful' })
            };
        }

        // Route requests based on path and method
        let response;
        
        switch (true) {
            case path === '/api/health' && httpMethod === 'GET':
                response = await handleHealthCheck();
                break;
                
            case path === '/api/users' && httpMethod === 'GET':
                response = await handleGetUsers(queryStringParameters);
                break;
                
            case path === '/api/users' && httpMethod === 'POST':
                response = await handleCreateUser(body);
                break;
                
            case path.startsWith('/api/users/') && httpMethod === 'GET':
                const userId = path.split('/')[3];
                response = await handleGetUser(userId);
                break;
                
            case path.startsWith('/api/users/') && httpMethod === 'PUT':
                const userIdToUpdate = path.split('/')[3];
                response = await handleUpdateUser(userIdToUpdate, body);
                break;
                
            case path.startsWith('/api/users/') && httpMethod === 'DELETE':
                const userIdToDelete = path.split('/')[3];
                response = await handleDeleteUser(userIdToDelete);
                break;
                
            case path === '/api/data' && httpMethod === 'GET':
                response = await handleGetData(queryStringParameters);
                break;
                
            case path === '/api/upload' && httpMethod === 'POST':
                response = await handleFileUpload(body);
                break;
                
            default:
                response = {
                    statusCode: 404,
                    body: { error: 'Not Found', message: `Route ${httpMethod} ${path} not found` }
                };
        }

        return {
            statusCode: response.statusCode || 200,
            headers,
            body: JSON.stringify(response.body)
        };

    } catch (error) {
        console.error('Error processing request:', error);
        
        return {
            statusCode: 500,
            headers,
            body: JSON.stringify({
                error: 'Internal Server Error',
                message: error.message,
                requestId: context.awsRequestId
            })
        };
    }
};

/**
 * Health check endpoint
 */
async function handleHealthCheck() {
    const timestamp = new Date().toISOString();
    
    return {
        statusCode: 200,
        body: {
            status: 'healthy',
            timestamp,
            service: 'Amazon Cloud Project API',
            version: '1.0.0',
            region: process.env.AWS_REGION,
            environment: process.env.ENVIRONMENT || 'dev',
            runtime: 'Node.js 18.x',
            message: 'API is running successfully!'
        }
    };
}

/**
 * Get all users with optional pagination
 * Note: This is a mock implementation for now
 */
async function handleGetUsers(queryParams) {
    const { limit = 50, lastKey } = queryParams;
    
    // Mock response for now
    const mockUsers = [
        {
            id: 'user_1698234567_abc123',
            name: 'John Doe',
            email: 'john.doe@example.com',
            createdAt: new Date().toISOString()
        },
        {
            id: 'user_1698234568_def456',
            name: 'Jane Smith', 
            email: 'jane.smith@example.com',
            createdAt: new Date().toISOString()
        }
    ];
    
    return {
        statusCode: 200,
        body: {
            users: mockUsers,
            count: mockUsers.length,
            message: 'Mock data - DynamoDB integration coming soon'
        }
    };
}

/**
 * Get a specific user by ID
 * Note: This is a mock implementation for now
 */
async function handleGetUser(userId) {
    // Mock response for now
    const mockUser = {
        id: userId,
        name: 'Mock User',
        email: 'mock.user@example.com',
        createdAt: new Date().toISOString()
    };
    
    return {
        statusCode: 200,
        body: { 
            user: mockUser,
            message: 'Mock data - DynamoDB integration coming soon'
        }
    };
}

/**
 * Create a new user
 * Note: This is a mock implementation for now
 */
async function handleCreateUser(userData) {
    // Validate required fields
    const { name, email } = userData;
    
    if (!name || !email) {
        return {
            statusCode: 400,
            body: { error: 'Name and email are required' }
        };
    }
    
    // Generate user ID
    const userId = `user_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
    
    const user = {
        id: userId,
        name,
        email,
        createdAt: new Date().toISOString(),
        ...userData
    };
    
    return {
        statusCode: 201,
        body: { 
            user,
            message: 'Mock creation - DynamoDB integration coming soon'
        }
    };
}

/**
 * Update an existing user
 * Note: This is a mock implementation for now
 */
async function handleUpdateUser(userId, updateData) {
    const timestamp = new Date().toISOString();
    
    const updatedUser = {
        id: userId,
        ...updateData,
        updatedAt: timestamp
    };
    
    return {
        statusCode: 200,
        body: { 
            user: updatedUser,
            message: 'Mock update - DynamoDB integration coming soon'
        }
    };
}

/**
 * Delete a user
 * Note: This is a mock implementation for now
 */
async function handleDeleteUser(userId) {
    return {
        statusCode: 200,
        body: { 
            message: `User ${userId} deleted successfully (mock)`,
            note: 'DynamoDB integration coming soon'
        }
    };
}

/**
 * Get data with filtering and sorting
 * Note: This is a mock implementation for now
 */
async function handleGetData(queryParams) {
    const { category, sortBy = 'createdAt', order = 'desc' } = queryParams;
    
    // Mock data
    const mockData = [
        {
            id: 'data_1',
            category: 'analytics',
            value: 'Sample analytics data',
            createdAt: new Date().toISOString()
        },
        {
            id: 'data_2',
            category: 'metrics',
            value: 'Sample metrics data',
            createdAt: new Date().toISOString()
        }
    ];
    
    return {
        statusCode: 200,
        body: {
            data: mockData,
            count: mockData.length,
            filters: { category, sortBy, order },
            message: 'Mock data - DynamoDB integration coming soon'
        }
    };
}

/**
 * Handle file upload to S3
 * Note: This is a mock implementation for now
 */
async function handleFileUpload(uploadData) {
    const { fileName, fileContent, contentType = 'application/octet-stream' } = uploadData;
    
    if (!fileName || !fileContent) {
        return {
            statusCode: 400,
            body: { error: 'fileName and fileContent are required' }
        };
    }
    
    const mockUploadResult = {
        message: 'File upload processed (mock)',
        fileName: fileName,
        contentType: contentType,
        size: fileContent.length,
        timestamp: new Date().toISOString(),
        note: 'S3 integration coming soon'
    };
    
    return {
        statusCode: 200,
        body: mockUploadResult
    };
}