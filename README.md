ArtLink is a decentralized platform enabling artists to collaboratively create and manage NFT artworks on the Stacks blockchain. The system facilitates shared ownership, contribution tracking, and revenue distribution among collaborators.

## Overview

ArtLink transforms the way digital artists work together by providing a blockchain-based workflow for collaborative NFT creation. Artists can form creative partnerships, contribute to shared artworks, track individual contributions, and automatically distribute earnings based on agreed-upon terms.

## Core Features

### Collaborative NFT Creation
- Initialize collaborative art projects with multiple contributors
- Define contribution percentages for each collaborator
- Track project lifecycle from inception to completion
- Mint collaborative NFTs once all parties approve

### Contribution Management
- Record individual artist contributions with metadata
- Timestamp-based contribution history
- Immutable proof of creative input
- Transparent attribution system

### Revenue Distribution
- Automatic revenue splitting based on contribution percentages
- Direct payment distribution to collaborators
- Transparent financial tracking
- Support for primary sales and royalties

### Access Control
- Project-based permission management
- Collaborator-specific voting rights
- Owner controls for project management
- Secure contribution approval workflow

## Technical Architecture

### Smart Contract Structure

The ArtLink contract implements a comprehensive system with the following components:

- **Project Registry**: Manages collaborative art projects
- **Contribution Tracking**: Records individual artist inputs
- **NFT Minting**: Creates collaborative artwork tokens
- **Revenue Distribution**: Handles payment splitting
- **Access Management**: Controls permissions and approvals

### Data Models

**Art Project**
- Unique project identifier
- Project creator and status
- List of collaborators with percentages
- Artwork metadata and IPFS references
- Approval tracking mechanism

**Contributions**
- Contributor wallet address
- Contribution type and description
- Timestamp and verification status
- Linked to parent project

**NFT Metadata**
- Standard NFT properties
- Collaborative attribution
- Historical contribution data
- Creator information

## Usage Workflow

1. **Project Initialization**: Lead artist creates a collaborative project
2. **Collaborator Addition**: Invite artists and set contribution shares
3. **Contribution Submission**: Each artist records their creative input
4. **Approval Process**: Collaborators vote on project completion
5. **NFT Minting**: Generate the final collaborative NFT
6. **Revenue Distribution**: Automatic payment splitting on sales

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet configured
- Node.js environment

### Installation

```bash
cd artlink
clarinet check
```

### Running Tests

```bash
npm test
```

### Deployment

Configure your deployment settings in `Clarinet.toml` and deploy to your target network.

## Contract Functions

### Write Functions
- `create-project`: Initialize a new collaborative art project
- `add-collaborator`: Add artist to existing project
- `submit-contribution`: Record individual creative input
- `approve-contribution`: Verify collaborator contribution
- `finalize-project`: Mark project as complete
- `mint-collaborative-nft`: Generate final NFT
- `distribute-revenue`: Split payments among collaborators
- `update-project-status`: Modify project lifecycle state

### Read Functions
- `get-project-details`: Retrieve full project information
- `get-collaborators`: List all project contributors
- `get-contributions`: View contribution history
- `get-revenue-share`: Calculate individual payment amounts
- `is-collaborator`: Verify project membership
- `get-project-status`: Check current project state

## Security Considerations

- All write operations include proper authorization checks
- Revenue distribution uses safe STX transfer mechanisms
- Project ownership is immutable once established
- Contribution records cannot be altered after approval

## Configuration Files

- `Clarinet.toml`: Project configuration and contract definitions
- `package.json`: Node.js dependencies and scripts
- `settings/`: Network-specific deployment settings

## License

This project is released under MIT License.

## Contributing

ArtLink welcomes contributions from the developer community. Please follow standard pull request procedures.

## Support

For technical assistance or feature requests, please open an issue in the project repository.
