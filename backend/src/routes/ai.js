const express = require('express');
const { pool } = require('../../config/database');
const { OpenAIService } = require('../services/openai');
const router = express.Router();

// Get all AI conversations for a user
router.get('/conversations', async (req, res) => {
  try {
    const { page = 1, limit = 10 } = req.query;
    const offset = (page - 1) * limit;

    const conversationsResult = await pool.query(
      `SELECT c.id, c.title, c.document_id, d.title as document_title, 
              c.created_at, c.updated_at
       FROM ai_conversations c
       LEFT JOIN documents d ON c.document_id = d.id
       WHERE c.user_id = $1
       ORDER BY c.updated_at DESC
       LIMIT $2 OFFSET $3`,
      [req.user.id, limit, offset]
    );

    // Get total count
    const totalResult = await pool.query(
      'SELECT COUNT(*) FROM ai_conversations WHERE user_id = $1',
      [req.user.id]
    );
    const total = parseInt(totalResult.rows[0].count);

    res.json({
      conversations: conversationsResult.rows,
      pagination: {
        page: parseInt(page),
        limit: parseInt(limit),
        total,
        pages: Math.ceil(total / limit)
      }
    });
  } catch (error) {
    console.error('Get conversations error:', error);
    res.status(500).json({ error: 'Server error fetching conversations' });
  }
});

// Create a new AI conversation
router.post('/conversations', async (req, res) => {
  try {
    const { document_id, title } = req.body;

    const newConversation = await pool.query(
      `INSERT INTO ai_conversations (user_id, document_id, title)
       VALUES ($1, $2, $3)
       RETURNING id, title, document_id, created_at, updated_at`,
      [req.user.id, document_id, title || 'New Conversation']
    );

    res.status(201).json({
      message: 'Conversation created successfully',
      conversation: newConversation.rows[0]
    });
  } catch (error) {
    console.error('Create conversation error:', error);
    res.status(500).json({ error: 'Server error creating conversation' });
  }
});

// Get messages for a specific conversation
router.get('/conversations/:conversationId/messages', async (req, res) => {
  try {
    const { conversationId } = req.params;

    const messagesResult = await pool.query(
      `SELECT id, role, content, created_at
       FROM ai_messages
       WHERE conversation_id = $1
       ORDER BY created_at ASC`,
      [conversationId]
    );

    res.json({ messages: messagesResult.rows });
  } catch (error) {
    console.error('Get messages error:', error);
    res.status(500).json({ error: 'Server error fetching messages' });
  }
});

// Send a message to AI and get response
router.post('/conversations/:conversationId/messages', async (req, res) => {
  try {
    const { conversationId } = req.params;
    const { message, document_context } = req.body;

    // Verify conversation belongs to user
    const conversationResult = await pool.query(
      `SELECT c.id, c.document_id, d.title as document_title, d.ocr_text
       FROM ai_conversations c
       LEFT JOIN documents d ON c.document_id = d.id
       WHERE c.id = $1 AND c.user_id = $2`,
      [conversationId, req.user.id]
    );

    if (conversationResult.rows.length === 0) {
      return res.status(404).json({ error: 'Conversation not found' });
    }

    const conversation = conversationResult.rows[0];

    // Save user message
    const userMessageResult = await pool.query(
      `INSERT INTO ai_messages (conversation_id, role, content)
       VALUES ($1, 'user', $2)
       RETURNING id, role, content, created_at`,
      [conversationId, message]
    );

    // Get AI response using OpenAI service
    let aiResponse;
    try {
      // Use provided document context or fall back to document's OCR text
      const context = document_context || conversation.ocr_text || '';
      aiResponse = await OpenAIService.askQuestion(message, context);
    } catch (aiError) {
      console.error('OpenAI API error:', aiError);
      aiResponse = "I'm sorry, I'm having trouble connecting to the AI service right now. Please try again later.";
    }

    // Save AI response
    const aiMessageResult = await pool.query(
      `INSERT INTO ai_messages (conversation_id, role, content)
       VALUES ($1, 'assistant', $2)
       RETURNING id, role, content, created_at`,
      [conversationId, aiResponse]
    );

    // Update conversation updated_at timestamp
    await pool.query(
      'UPDATE ai_conversations SET updated_at = CURRENT_TIMESTAMP WHERE id = $1',
      [conversationId]
    );

    res.status(201).json({
      message: 'Message sent successfully',
      userMessage: userMessageResult.rows[0],
      aiMessage: aiMessageResult.rows[0]
    });
  } catch (error) {
    console.error('Send message error:', error);
    res.status(500).json({ error: 'Server error sending message' });
  }
});

// Delete a conversation
router.delete('/conversations/:conversationId', async (req, res) => {
  try {
    const { conversationId } = req.params;

    const deleteResult = await pool.query(
      `DELETE FROM ai_conversations 
       WHERE id = $1 AND user_id = $2
       RETURNING id`,
      [conversationId, req.user.id]
    );

    if (deleteResult.rows.length === 0) {
      return res.status(404).json({ error: 'Conversation not found' });
    }

    res.json({ message: 'Conversation deleted successfully' });
  } catch (error) {
    console.error('Delete conversation error:', error);
    res.status(500).json({ error: 'Server error deleting conversation' });
  }
});

// Summarize document content
router.post('/summarize', async (req, res) => {
  try {
    const { document_id, text } = req.body;

    // Verify document belongs to user if document_id is provided
    if (document_id) {
      const documentResult = await pool.query(
        'SELECT id FROM documents WHERE id = $1 AND user_id = $2',
        [document_id, req.user.id]
      );

      if (documentResult.rows.length === 0) {
        return res.status(404).json({ error: 'Document not found' });
      }
    }

    // Use provided text or fetch from document
    let contentToSummarize = text;
    if (!contentToSummarize && document_id) {
      const documentResult = await pool.query(
        'SELECT ocr_text FROM documents WHERE id = $1',
        [document_id]
      );
      contentToSummarize = documentResult.rows[0]?.ocr_text || '';
    }

    if (!contentToSummarize) {
      return res.status(400).json({ error: 'No content provided for summarization' });
    }

    // Get summary using OpenAI
    let summary;
    try {
      summary = await OpenAIService.summarizeDocument(contentToSummarize);
    } catch (aiError) {
      console.error('OpenAI summarization error:', aiError);
      summary = "I'm sorry, I'm having trouble generating a summary right now. Please try again later.";
    }

    res.json({
      summary,
      document_id: document_id || null
    });
  } catch (error) {
    console.error('Summarize error:', error);
    res.status(500).json({ error: 'Server error generating summary' });
  }
});

// Generate embeddings for document (for advanced search)
router.post('/embeddings', async (req, res) => {
  try {
    const { document_id } = req.body;

    // Verify document belongs to user
    const documentResult = await pool.query(
      'SELECT id, ocr_text FROM documents WHERE id = $1 AND user_id = $2',
      [document_id, req.user.id]
    );

    if (documentResult.rows.length === 0) {
      return res.status(404).json({ error: 'Document not found' });
    }

    const document = documentResult.rows[0];
    
    if (!document.ocr_text) {
      return res.status(400).json({ error: 'Document has no text content for embedding' });
    }

    // This would typically integrate with Pinecone/Weaviate
    // For now, we'll just return a success message
    // In a real implementation, you would:
    // 1. Split text into chunks
    // 2. Generate embeddings for each chunk
    // 3. Store in vector database
    // 4. Save references in document_embeddings table

    res.json({
      message: 'Embeddings generation started',
      document_id,
      status: 'processing'
    });
  } catch (error) {
    console.error('Embeddings error:', error);
    res.status(500).json({ error: 'Server error generating embeddings' });
  }
});

module.exports = router;