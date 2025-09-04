const admin = require('firebase-admin');
const { v4: uuidv4 } = require('uuid');

class FirebaseService {
    constructor() {
        if (!admin.apps.length) {
            admin.initializeApp({
                credential: admin.credential.cert({
                    projectId: process.env.FIREBASE_PROJECT_ID,
                    privateKey: process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n'),
                    clientEmail: process.env.FIREBASE_CLIENT_EMAIL
                }),
                storageBucket: process.env.STORAGE_BUCKET
            });
        }
        
        this.storage = admin.storage();
        this.bucket = this.storage.bucket();
    }

    // Upload file to Firebase Storage
    async uploadFile(fileBuffer, fileName, userId, folder = 'documents') {
        try {
            const fileExtension = fileName.split('.').pop();
            const uniqueFileName = `${folder}/${userId}/${uuidv4()}.${fileExtension}`;
            
            const file = this.bucket.file(uniqueFileName);
            
            await file.save(fileBuffer, {
                metadata: {
                    contentType: this.getContentType(fileExtension),
                    metadata: {
                        originalName: fileName,
                        uploadedBy: userId,
                        uploadedAt: new Date().toISOString()
                    }
                }
            });

            // Make the file publicly accessible (optional)
            await file.makePublic();

            return {
                filePath: uniqueFileName,
                publicUrl: `https://storage.googleapis.com/${this.bucket.name}/${uniqueFileName}`,
                fileName: uniqueFileName
            };
        } catch (error) {
            console.error('Firebase upload error:', error);
            throw new Error('Failed to upload file to cloud storage');
        }
    }

    // Delete file from Firebase Storage
    async deleteFile(filePath) {
        try {
            const file = this.bucket.file(filePath);
            await file.delete();
            return true;
        } catch (error) {
            console.error('Firebase delete error:', error);
            throw new Error('Failed to delete file from cloud storage');
        }
    }

    // Get file metadata
    async getFileMetadata(filePath) {
        try {
            const file = this.bucket.file(filePath);
            const [metadata] = await file.getMetadata();
            return metadata;
        } catch (error) {
            console.error('Firebase metadata error:', error);
            throw new Error('Failed to get file metadata');
        }
    }

    // Generate signed URL for temporary access
    async generateSignedUrl(filePath, expiresInMinutes = 15) {
        try {
            const file = this.bucket.file(filePath);
            const [signedUrl] = await file.getSignedUrl({
                action: 'read',
                expires: Date.now() + expiresInMinutes * 60 * 1000
            });
            return signedUrl;
        } catch (error) {
            console.error('Firebase signed URL error:', error);
            throw new Error('Failed to generate signed URL');
        }
    }

    // Helper method to get content type based on file extension
    getContentType(extension) {
        const contentTypes = {
            'pdf': 'application/pdf',
            'epub': 'application/epub+zip',
            'txt': 'text/plain',
            'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'jpg': 'image/jpeg',
            'jpeg': 'image/jpeg',
            'png': 'image/png',
            'html': 'text/html',
            'json': 'application/json'
        };

        return contentTypes[extension.toLowerCase()] || 'application/octet-stream';
    }

    // Check if file exists
    async fileExists(filePath) {
        try {
            const file = this.bucket.file(filePath);
            const [exists] = await file.exists();
            return exists;
        } catch (error) {
            console.error('Firebase exists check error:', error);
            return false;
        }
    }

    // Get all files for a user
    async listUserFiles(userId, folder = 'documents') {
        try {
            const [files] = await this.bucket.getFiles({
                prefix: `${folder}/${userId}/`
            });

            return files.map(file => ({
                name: file.name,
                size: file.metadata.size,
                updated: file.metadata.updated,
                publicUrl: `https://storage.googleapis.com/${this.bucket.name}/${file.name}`
            }));
        } catch (error) {
            console.error('Firebase list files error:', error);
            throw new Error('Failed to list user files');
        }
    }
}

module.exports = {
    FirebaseService: new FirebaseService()
};