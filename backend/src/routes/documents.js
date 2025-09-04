const express = require('express');
const { pool } = require('../../config/database');
const multer = require('multer');
const { v4: uuidv4 } = require('uuid');
const path = require('path');
const { FirebaseService } = require('../services/firebase');

const router = express.Router();

// Configure multer for file uploads
const storage = multer.memoryStorage();
const upload = multer({
  storage: storage,
  limits: {
    fileSize: 50 * 1024 * 1024, // 50MB limit
  },
  fileFilter: (req, file, cb) => {
    const allowedTypes = /pdf|epub|txt|docx|jpg|jpeg|png/;
    const extname = allowedTypes.test(path.extname(file.originalname).toLowerCase());
    const mimetype = allowedTypes.test(file.mimetype);

    if (mimetype && extname) {
      return cb(null, true);
    } else {
      cb(new Error('Invalid file type. Only PDF, EPUB, TXT, DOCX, JPG, JPEG, PNG files are allowed.'));
    }
  }
});

// Get all documents for a user
router.get('/', async (req, res) => {
  try {
    const { page = 1, limit = 10, search = '' } = req.query;
    const offset = (page - 1) * limit;

    // Validate query parameters
    const pageNum = parseInt(page);
    const limitNum = parseInt(limit);
    
    if (pageNum < 1 || limitNum < 1 || limitNum > 100) {
      return res.status(400).json({
        error: 'Invalid pagination parameters. Page must be >= 1, limit must be between 1 and 100.'
      });
    }

    let query = `
      SELECT id, title, file_name, file_type, file_size, page_count,
             is_searchable, cloud_storage_url, created_at
      FROM documents
      WHERE user_id = $1
    `;
    let queryParams = [req.user.id];
    let count = 1;

    if (search && search.trim().length > 0) {
      query += ` AND (title ILIKE $${++count} OR ocr_text ILIKE $${count})`;
      queryParams.push(`%${search.trim()}%`);
    }

    query += ` ORDER BY created_at DESC LIMIT $${++count} OFFSET $${++count}`;
    queryParams.push(limitNum, offset);

    const documentsResult = await pool.query(query, queryParams);

    // Get total count for pagination
    let countQuery = 'SELECT COUNT(*) FROM documents WHERE user_id = $1';
    let countParams = [req.user.id];

    if (search && search.trim().length > 0) {
      countQuery += ' AND (title ILIKE $2 OR ocr_text ILIKE $2)';
      countParams.push(`%${search.trim()}%`);
    }

    const totalResult = await pool.query(countQuery, countParams);
    const total = parseInt(totalResult.rows[0].count);

    res.json({
      success: true,
      data: {
        documents: documentsResult.rows,
        pagination: {
          page: pageNum,
          limit: limitNum,
          total,
          pages: Math.ceil(total / limitNum)
        }
      }
    });
  } catch (error) {
    console.error('Get documents error:', error);
    res.status(500).json({
      success: false,
      error: 'Unable to fetch documents at this time. Please try again later.'
    });
  }
});

// Get a specific document
router.get('/:id', async (req, res) => {
  try {
    const { id } = req.params;

    const documentResult = await pool.query(
      `SELECT id, title, file_name, file_type, file_size, page_count,
              is_searchable, ocr_text, cloud_storage_url, created_at
       FROM documents
       WHERE id = $1 AND user_id = $2`,
      [id, req.user.id]
    );

    if (documentResult.rows.length === 0) {
      return res.status(404).json({
        success: false,
        error: 'Document not found. Please check the document ID.'
      });
    }

    res.json({
      success: true,
      data: { document: documentResult.rows[0] }
    });
  } catch (error) {
    console.error('Get document error:', error);
    res.status(500).json({
      success: false,
      error: 'Unable to fetch document details. Please try again later.'
    });
  }
});

// Upload a new document
router.post('/upload', upload.single('document'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ error: 'No file uploaded' });
    }

    const { title } = req.body;
    const file = req.file;

    // Determine file type based on mimetype or extension
    let fileType = 'other';
    if (file.mimetype.includes('pdf')) fileType = 'pdf';
    else if (file.mimetype.includes('epub')) fileType = 'epub';
    else if (file.mimetype.includes('text')) fileType = 'text';
    else if (file.mimetype.includes('image')) fileType = 'image';
    else if (file.mimetype.includes('word')) fileType = 'docx';

    // Upload file to Firebase Storage
    const uploadResult = await FirebaseService.uploadFile(
      file.buffer,
      file.originalname,
      req.user.id
    );

    const newDocument = await pool.query(
      `INSERT INTO documents
       (user_id, title, file_name, file_path, file_size, file_type, page_count, cloud_storage_url)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id, title, file_name, file_type, file_size, cloud_storage_url, created_at`,
      [
        req.user.id,
        title || file.originalname,
        file.originalname,
        uploadResult.filePath, // Store Firebase file path
        file.size,
        fileType,
        1, // Default page count, can be updated later
        uploadResult.publicUrl // Store public URL for direct access
      ]
    );

    res.status(201).json({
      message: 'Document uploaded successfully to cloud storage',
      document: newDocument.rows[0]
    });
  } catch (error) {
    console.error('Upload document error:', error);
    res.status(500).json({ error: 'Server error uploading document: ' + error.message });
  }
});

// Update document metadata
router.put('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    const { title, ocr_text, is_searchable, page_count } = req.body;

    const updateResult = await pool.query(
      `UPDATE documents 
       SET title = COALESCE($1, title),
           ocr_text = COALESCE($2, ocr_text),
           is_searchable = COALESCE($3, is_searchable),
           page_count = COALESCE($4, page_count),
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $5 AND user_id = $6
       RETURNING id, title, file_name, file_type, file_size, page_count, is_searchable, created_at`,
      [title, ocr_text, is_searchable, page_count, id, req.user.id]
    );

    if (updateResult.rows.length === 0) {
      return res.status(404).json({ error: 'Document not found' });
    }

    res.json({
      message: 'Document updated successfully',
      document: updateResult.rows[0]
    });
  } catch (error) {
    console.error('Update document error:', error);
    res.status(500).json({ error: 'Server error updating document' });
  }
});

// Delete a document
router.delete('/:id', async (req, res) => {
  try {
    const { id } = req.params;

    // First get the document to know the file path in Firebase
    const documentResult = await pool.query(
      'SELECT file_path FROM documents WHERE id = $1 AND user_id = $2',
      [id, req.user.id]
    );

    if (documentResult.rows.length === 0) {
      return res.status(404).json({ error: 'Document not found' });
    }

    const filePath = documentResult.rows[0].file_path;

    // Delete from Firebase Storage
    await FirebaseService.deleteFile(filePath);

    // Then delete from database
    const deleteResult = await pool.query(
      'DELETE FROM documents WHERE id = $1 AND user_id = $2 RETURNING id',
      [id, req.user.id]
    );

    res.json({ message: 'Document deleted successfully from cloud storage and database' });
  } catch (error) {
    console.error('Delete document error:', error);
    res.status(500).json({ error: 'Server error deleting document: ' + error.message });
  }
});

// Get annotations for a document
router.get('/:id/annotations', async (req, res) => {
  try {
    const { id } = req.params;

    const annotationsResult = await pool.query(
      `SELECT id, type, color, page_number, content, start_position, end_position, created_at
       FROM annotations 
       WHERE document_id = $1 AND user_id = $2
       ORDER BY created_at DESC`,
      [id, req.user.id]
    );

    res.json({ annotations: annotationsResult.rows });
  } catch (error) {
    console.error('Get annotations error:', error);
    res.status(500).json({ error: 'Server error fetching annotations' });
  }
});

// Add annotation to document
router.post('/:id/annotations', async (req, res) => {
  try {
    const { id } = req.params;
    const { type, color, page_number, content, start_position, end_position } = req.body;

    const newAnnotation = await pool.query(
      `INSERT INTO annotations 
       (document_id, user_id, type, color, page_number, content, start_position, end_position)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id, type, color, page_number, content, start_position, end_position, created_at`,
      [id, req.user.id, type, color, page_number, content, start_position, end_position]
    );

    res.status(201).json({
      message: 'Annotation added successfully',
      annotation: newAnnotation.rows[0]
    });
  } catch (error) {
    console.error('Add annotation error:', error);
    res.status(500).json({ error: 'Server error adding annotation' });
  }
});

// Delete annotation
router.delete('/annotations/:annotationId', async (req, res) => {
  try {
    const { annotationId } = req.params;

    const deleteResult = await pool.query(
      `DELETE FROM annotations 
       WHERE id = $1 AND user_id = $2
       RETURNING id`,
      [annotationId, req.user.id]
    );

    if (deleteResult.rows.length === 0) {
      return res.status(404).json({ error: 'Annotation not found' });
    }

    res.json({ message: 'Annotation deleted successfully' });
  } catch (error) {
    console.error('Delete annotation error:', error);
    res.status(500).json({ error: 'Server error deleting annotation' });
  }
});

module.exports = router;