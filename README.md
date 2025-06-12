# 📚 Blockchain Textbook Publishing Platform

A decentralized platform for publishing and accessing open-access learning materials on the Stacks blockchain. Authors can publish textbooks, set prices, and earn directly from their work while students get access to quality educational content.

## ✨ Features

- 📖 **Publish Textbooks**: Authors can publish educational content with metadata
- 💰 **Flexible Pricing**: Support for both free and paid textbooks
- 🔐 **Access Control**: Secure purchase and download system
- ⭐ **Review System**: Users can rate and review textbooks
- 📊 **Author Analytics**: Track downloads, earnings, and performance
- 🏦 **Automated Payments**: Direct payments to authors with platform fees

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
clarinet new textbook-publishing
cd textbook-publishing
```

Copy the contract code to `contracts/textbook-publishing.clar`

### Testing

```bash
clarinet console
```

## 📋 Contract Functions

### 📝 Publishing Functions

#### `publish-textbook`
Publish a new textbook to the platform.

**Parameters:**
- `title`: Textbook title (max 100 chars)
- `description`: Textbook description (max 500 chars) 
- `content-hash`: IPFS or content hash (max 64 chars)
- `price`: Price in microSTX (0 for free books)
- `is-free`: Boolean indicating if book is free

**Example:**
```clarity
(contract-call? .textbook-publishing publish-textbook 
  "Introduction to Blockchain" 
  "A comprehensive guide to blockchain technology" 
  "QmX1234567890abcdef" 
  u1000000 
  false)
```

### 💳 Purchase Functions

#### `purchase-textbook`
Purchase a paid textbook.

**Parameters:**
- `textbook-id`: ID of the textbook to purchase

**Example:**
```clarity
(contract-call? .textbook-publishing purchase-textbook u1)
```

#### `download-free-textbook`
Download a free textbook.

**Parameters:**
- `textbook-id`: ID of the free textbook

**Example:**
```clarity
(contract-call? .textbook-publishing download-free-textbook u1)
```

### ⭐ Review Functions

#### `add-review`
Add a review and rating for a purchased textbook.

**Parameters:**
- `textbook-id`: ID of the textbook
- `rating`: Rating from 1-5
- `review-text`: Review text (max 300 chars)

**Example:**
```clarity
(contract-call? .textbook-publishing add-review u1 u5 "Excellent textbook!")
```

### 🔍 Read-Only Functions

#### `get-textbook`
Get textbook information by ID.

#### `has-access`
Check if a user has access to a textbook.

#### `get-author-stats`
Get statistics for an author.

#### `get-textbook-ratings`
Get rating statistics for a textbook.

## 🏗️ Architecture

### Data Structures

- **Textbooks**: Core textbook metadata and statistics
- **User Purchases**: Track user access and purchase history
- **Author Stats**: Aggregate statistics for authors
- **Reviews**: User reviews and ratings
- **Ratings**: Aggregated rating data

### 💰 Economics

- Platform fee: 5% (configurable by contract owner)
- Direct payments to authors
- Support for free and paid content
- Transparent earnings tracking

## 🛡️ Security Features

- Access control for textbook management
- Purchase verification for reviews
- Owner-only administrative functions
- Input validation and error handling

## 🎯 Use Cases

- 🎓 **Educational Institutions**: Publish course materials
- 👨‍🏫 **Independent Authors**: Monetize educational content
- 👨‍🎓 **Students**: Access quality learning materials
- 🏢 **Training Companies**: Distribute training materials

## 🔮 Future Enhancements

- Multi-chapter textbook support
- Subscription models
- Author collaboration features
