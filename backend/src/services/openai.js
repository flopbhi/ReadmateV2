const OpenAI = require('openai');

class OpenAIService {
    constructor() {
        this.openai = new OpenAI({
            apiKey: process.env.OPENAI_API_KEY
        });
    }

    async askQuestion(question, documentContext) {
        try {
            const systemPrompt = `
                You are an AI assistant that helps users understand documents. 
                You will be provided with context from a document and a user's question.
                Answer the question based ONLY on the provided document context.
                If the answer cannot be found in the context, say "I couldn't find information about this in the document."
                Be concise and helpful.
            `;

            const completion = await this.openai.chat.completions.create({
                model: "gpt-3.5-turbo",
                messages: [
                    { role: "system", content: systemPrompt },
                    { role: "user", content: `Document Context:\n${documentContext}\n\nQuestion: ${question}` }
                ],
                max_tokens: 500,
                temperature: 0.7
            });

            return completion.choices[0].message.content.trim();
        } catch (error) {
            console.error('OpenAI API error:', error);
            throw new Error('Failed to get response from AI service');
        }
    }

    async summarizeDocument(documentText) {
        try {
            const systemPrompt = `
                You are an AI assistant that summarizes documents.
                Create a concise summary of the provided document content.
                Focus on the main points and key information.
                Keep the summary to 3-5 paragraphs maximum.
            `;

            const completion = await this.openai.chat.completions.create({
                model: "gpt-3.5-turbo",
                messages: [
                    { role: "system", content: systemPrompt },
                    { role: "user", content: `Please summarize this document:\n\n${documentText}` }
                ],
                max_tokens: 300,
                temperature: 0.5
            });

            return completion.choices[0].message.content.trim();
        } catch (error) {
            console.error('OpenAI summarization error:', error);
            throw new Error('Failed to generate summary');
        }
    }

    async generateEmbeddings(text) {
        try {
            const response = await this.openai.embeddings.create({
                model: "text-embedding-ada-002",
                input: text
            });

            return response.data[0].embedding;
        } catch (error) {
            console.error('OpenAI embeddings error:', error);
            throw new Error('Failed to generate embeddings');
        }
    }
}

module.exports = {
    OpenAIService: new OpenAIService()
};